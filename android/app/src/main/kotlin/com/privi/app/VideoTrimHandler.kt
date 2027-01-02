package com.privi.app

import android.media.MediaCodec
import android.media.MediaExtractor
import android.media.MediaFormat
import android.media.MediaMetadataRetriever
import android.media.MediaMuxer
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.os.StatFs
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.nio.ByteBuffer
import java.util.concurrent.ConcurrentHashMap
import java.util.concurrent.ExecutorService
import java.util.concurrent.Executors
import java.util.concurrent.atomic.AtomicBoolean

/**
 * Lossless trimming with the platform extractor and muxer. Samples are copied,
 * never decoded, so every kept range must begin at a video keyframe.
 *
 * This class only reads the source and writes new files. It never replaces,
 * moves, or deletes the source.
 */
class VideoTrimHandler(messenger: BinaryMessenger) : MethodChannel.MethodCallHandler {
    private val channel = MethodChannel(messenger, CHANNEL).also { it.setMethodCallHandler(this) }
    private val main = Handler(Looper.getMainLooper())

    // Keyframe lookups stay responsive while a long export is running.
    private val queries = Executors.newSingleThreadExecutor()
    private val exports = Executors.newSingleThreadExecutor()
    private val jobs = ConcurrentHashMap<String, AtomicBoolean>()

    // Confined to [queries].
    private var keyframes: KeyframeSource? = null

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            // Earlier extractors ignore or misread MP4 edit lists, so cuts and
            // lip sync would be off from what the player shows.
            "isSupported" -> result.success(Build.VERSION.SDK_INT >= Build.VERSION_CODES.R)
            "inspect" -> run(queries, result) { inspect(call.required("path")) }
            "keyframesAround" -> run(queries, result) {
                keyframeSource(call.required("path")).around(call.micros("timeUs"))
            }
            "keyframesIn" -> run(queries, result) {
                keyframeSource(call.required("path")).within(
                    call.micros("fromUs"),
                    call.micros("toUs"),
                    call.required<Int>("limit"),
                )
            }
            "closeSource" -> run(queries, result) {
                keyframes?.close()
                keyframes = null
                null
            }
            "export" -> {
                val id = call.required<String>("jobId")
                val cancelled = AtomicBoolean()
                jobs[id] = cancelled
                run(exports, result) {
                    try {
                        export(id, call.required("path"), outputs(call), cancelled)
                    } finally {
                        jobs.remove(id)
                    }
                }
            }
            "cancel" -> {
                jobs[call.required<String>("jobId")]?.set(true)
                result.success(null)
            }
            else -> result.notImplemented()
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
        jobs.values.forEach { it.set(true) }
        queries.execute {
            keyframes?.close()
            keyframes = null
        }
        queries.shutdown()
        exports.shutdown()
    }

    private fun run(executor: ExecutorService, result: MethodChannel.Result, block: () -> Any?) {
        executor.execute {
            try {
                val value = block()
                main.post { result.success(value) }
            } catch (error: TrimException) {
                main.post { result.error(error.code, error.message, null) }
            } catch (error: Exception) {
                android.util.Log.w(TAG, "trim operation failed", error)
                main.post { result.error("failed", "${error.javaClass.simpleName}: ${error.message}", null) }
            }
        }
    }

    private fun keyframeSource(path: String): KeyframeSource {
        keyframes?.let {
            if (it.path == path) return it
            it.close()
        }
        keyframes = null
        return KeyframeSource(path).also { keyframes = it }
    }

    private fun outputs(call: MethodCall): List<Output> =
        call.required<List<Map<String, Any>>>("outputs").map { output ->
            Output(
                File(output["path"] as String),
                (output["rangesUs"] as List<*>).map { range ->
                    val (start, end) = (range as List<*>).map { (it as Number).toLong() }
                    require(start in 0 until end) { "Invalid trim range $start..$end" }
                    TimeRange(start, end)
                },
            ).also { require(it.ranges.isNotEmpty()) { "An output needs at least one range" } }
        }

    private fun inspect(path: String): Map<String, Any?> {
        val file = File(path)
        val base = mapOf("sizeBytes" to file.length())
        val extractor = MediaExtractor()
        return try {
            extractor.setDataSource(path)
            val source = SourceTracks.read(extractor, path)
            base + mapOf(
                "status" to "supported",
                "durationUs" to source.durationUs,
                "audioTracks" to source.audio.size,
                "aspectRatio" to source.copiedAspect,
                "extension" to source.container.extension,
                "mimeType" to source.container.mimeType,
            )
        } catch (error: TrimException) {
            base + mapOf("status" to error.code)
        } catch (error: Exception) {
            android.util.Log.w(TAG, "trim source could not be read", error)
            base + mapOf("status" to "unreadable")
        } finally {
            extractor.release()
        }
    }

    private fun export(
        jobId: String,
        path: String,
        outputs: List<Output>,
        cancelled: AtomicBoolean,
    ): List<Map<String, Any?>> {
        val existing = outputs.firstOrNull { it.file.exists() }
        if (existing != null) throw TrimException("exists", "Trim output already exists")
        // Picture and sound start reading at different places, so each has its
        // own extractor.
        val picture = MediaExtractor()
        val sound = MediaExtractor()
        try {
            picture.setDataSource(path)
            sound.setDataSource(path)
            val source = SourceTracks.read(picture, path)
            requireSpace(File(path), source, outputs)
            picture.selectTrack(source.video)
            val progress = Progress(jobId, outputs.sumOf { output -> output.ranges.sumOf { it.clampedLength(source.durationUs) } })
            return outputs.map { output ->
                LosslessCopy(picture, sound, source, output, cancelled, progress).run()
            }
        } catch (error: Exception) {
            // Existing files were rejected above, so these belong to this job.
            outputs.forEach { it.file.delete() }
            throw error
        } finally {
            picture.release()
            sound.release()
        }
    }

    private fun requireSpace(file: File, source: SourceTracks, outputs: List<Output>) {
        val bytesPerUs = file.length().toDouble() / source.durationUs.coerceAtLeast(1L)
        val estimates = outputs.map { output ->
            (output.ranges.sumOf { it.clampedLength(source.durationUs) } * bytesPerUs).toLong()
        }
        // The platform MP4 writer addresses samples with 32-bit offsets.
        if (estimates.any { it > MAX_OUTPUT_BYTES }) {
            throw TrimException("too_large", "A trimmed file would exceed the 4 GB muxer limit")
        }
        val directory = checkNotNull(outputs.first().file.parentFile) { "Trim output has no directory" }
        if (StatFs(directory.path).availableBytes < estimates.sum() * 105 / 100 + SPACE_MARGIN_BYTES) {
            throw TrimException("no_space", "Not enough free storage for the trimmed video")
        }
    }

    private inner class Progress(private val jobId: String, private val totalUs: Long) {
        private var completedUs = 0L
        private var reportedAt = 0L

        fun report(withinRangeUs: Long) {
            val now = android.os.SystemClock.elapsedRealtime()
            if (now - reportedAt < PROGRESS_INTERVAL_MS) return
            reportedAt = now
            send(completedUs + withinRangeUs)
        }

        fun finishRange(lengthUs: Long) {
            completedUs += lengthUs
            send(completedUs)
        }

        private fun send(doneUs: Long) {
            val fraction = (doneUs.toDouble() / totalUs.coerceAtLeast(1L)).coerceIn(0.0, 1.0)
            main.post { channel.invokeMethod("progress", mapOf("jobId" to jobId, "fraction" to fraction)) }
        }
    }

    /** Copies every range of one output and verifies the finished file. */
    private class LosslessCopy(
        private val picture: MediaExtractor,
        private val sound: MediaExtractor,
        private val source: SourceTracks,
        private val output: Output,
        private val cancelled: AtomicBoolean,
        private val progress: Progress,
    ) {
        private var buffer = ByteBuffer.allocateDirect(source.initialBufferBytes)
        private val info = MediaCodec.BufferInfo()

        fun run(): Map<String, Any?> {
            val plans = output.ranges.map { plan(it) }
            // The muxer rejects a track without samples.
            val audio = source.audio.filter { track -> plans.any { hasAudio(track, it) } }
            val tracks = listOf(source.video) + audio
            val spans = tracks.associateWith { TrackSpan() }
            val muxer = MediaMuxer(output.file.path, source.container.muxerFormat)
            try {
                audio.forEach(sound::selectTrack)
                val targets = tracks.associateWith { muxer.addTrack(picture.getTrackFormat(it)) }
                if (source.container == Container.MP4) {
                    muxer.setOrientationHint(source.rotation)
                    source.location?.let { (latitude, longitude) -> muxer.setLocation(latitude, longitude) }
                }
                muxer.start()
                var offsetUs = 0L
                for (plan in plans) {
                    copy(plan, offsetUs, audio) { track, extractor, timeUs ->
                        write(muxer, targets.getValue(track), extractor, timeUs)
                        spans.getValue(track).add(timeUs)
                    }
                    // One shared offset keeps sound and picture aligned. Frames
                    // that later pictures depend on can run past the range.
                    offsetUs = maxOf(
                        offsetUs + minOf(plan.range.endUs, source.durationUs) - plan.baseUs,
                        spans.values.maxOf { it.endUs },
                    )
                    progress.finishRange(plan.range.clampedLength(source.durationUs))
                }
                endPicture(muxer, targets.getValue(source.video), offsetUs)
                // A failed stop means an unusable file and must reach the caller.
                muxer.stop()
            } finally {
                audio.forEach(sound::unselectTrack)
                muxer.release()
            }
            return verify(spans.values.toList())
        }

        /**
         * A range is addressed by presentation time, but samples are stored in
         * decode order. Stopping at the first sample past the end would drop
         * the reference that earlier B-frames need, so find the last sample,
         * in decode order, that is presented before the end. In an open GOP it
         * follows the next keyframe.
         */
        private fun plan(range: TimeRange): RangePlan {
            val baseUs: Long
            val seekUs: Long
            if (range.startUs == 0L) {
                // Sound can start before the first picture, and must stay.
                baseUs = minOf(source.firstUs, 0L)
                seekUs = 0L
            } else {
                val start = picture.syncAtOrBefore(range.startUs)
                // Starting earlier would keep pictures the user cut away.
                if (start == null || range.startUs - start.timeUs > SEEK_SLACK_US) {
                    throw TrimException("unsupported_video", "No keyframe at the start of a range")
                }
                baseUs = start.timeUs
                seekUs = start.seekUs
            }
            if (range.endUs >= source.durationUs) return RangePlan(range, baseUs, seekUs, Long.MAX_VALUE, null)
            picture.syncAtOrBefore(range.endUs - 1)
            var lastUs: Long? = null
            var afterEnd = 0
            while (!picture.atEnd && afterEnd <= MAX_REORDER_SAMPLES) {
                checkCancelled()
                val time = picture.sampleTime
                if (time < range.endUs) {
                    lastUs = time
                    afterEnd = 0
                } else {
                    afterEnd++
                }
                picture.advance()
            }
            return RangePlan(
                range,
                baseUs,
                seekUs,
                range.endUs,
                lastUs ?: throw TrimException("unsupported_video", "No video sample inside a range"),
            )
        }

        private fun hasAudio(track: Int, plan: RangePlan): Boolean {
            sound.selectTrack(track)
            try {
                seekSound(plan)
                while (!sound.atEnd && sound.sampleTime < plan.baseUs) sound.advance()
                return !sound.atEnd && sound.sampleTime < plan.endUs
            } finally {
                sound.unselectTrack(track)
            }
        }

        private fun seekSound(plan: RangePlan) =
            sound.seekTo((plan.baseUs - SOUND_LEAD_US).coerceAtLeast(0L), MediaExtractor.SEEK_TO_PREVIOUS_SYNC)

        /** Hands over the samples of one range, interleaved by time. */
        private fun copy(
            plan: RangePlan,
            offsetUs: Long,
            audio: List<Int>,
            write: (track: Int, extractor: MediaExtractor, timeUs: Long) -> Unit,
        ) {
            picture.seekTo(plan.seekUs, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
            if (audio.isNotEmpty()) seekSound(plan)
            val pending = audio.toMutableSet()
            var pictureDone = false
            while (true) {
                checkCancelled()
                val soundTrack = if (pending.isEmpty()) -1 else sound.sampleTrackIndex
                val soundUs = if (soundTrack < 0) Long.MAX_VALUE else sound.sampleTime
                pictureDone = pictureDone || picture.atEnd
                if (pictureDone && soundTrack < 0) break
                if (pictureDone || soundUs < picture.sampleTime) {
                    if (soundUs >= plan.endUs) {
                        sound.unselectTrack(soundTrack)
                        pending.remove(soundTrack)
                    } else {
                        if (soundUs >= plan.baseUs) write(soundTrack, sound, soundUs - plan.baseUs + offsetUs)
                        sound.advance()
                    }
                } else {
                    val pictureUs = picture.sampleTime
                    // Leading frames of an open GOP refer to the removed part.
                    if (pictureUs >= plan.baseUs) {
                        write(source.video, picture, pictureUs - plan.baseUs + offsetUs)
                        progress.report(pictureUs - plan.baseUs)
                    }
                    if (pictureUs == plan.lastVideoUs) pictureDone = true else picture.advance()
                }
            }
            // The next range reads every track again.
            (audio - pending).forEach(sound::selectTrack)
        }

        /**
         * Without this the MP4 muxer repeats the gap before the last picture
         * as its length, which adds seconds after a still screen recording.
         */
        private fun endPicture(muxer: MediaMuxer, target: Int, endUs: Long) {
            if (source.container != Container.MP4) return
            info.set(0, 0, endUs, MediaCodec.BUFFER_FLAG_END_OF_STREAM)
            muxer.writeSampleData(target, ByteBuffer.allocateDirect(0), info)
        }

        private fun write(muxer: MediaMuxer, target: Int, extractor: MediaExtractor, timeUs: Long) {
            val size = readSample(extractor)
            val sync = extractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC != 0
            info.set(0, size, timeUs, if (sync) MediaCodec.BUFFER_FLAG_KEY_FRAME else 0)
            muxer.writeSampleData(target, buffer, info)
        }

        private fun readSample(extractor: MediaExtractor): Int {
            while (true) {
                try {
                    buffer.clear()
                    val size = extractor.readSampleData(buffer, 0)
                    check(size >= 0) { "The extractor lost its current sample" }
                    return size
                } catch (error: IllegalArgumentException) {
                    if (buffer.capacity() >= MAX_SAMPLE_BYTES) throw error
                    buffer = ByteBuffer.allocateDirect(buffer.capacity() * 2)
                }
            }
        }

        /** Reopens the file and checks that every track reaches its last sample. */
        private fun verify(spans: List<TrackSpan>): Map<String, Any?> {
            val written = MediaExtractor()
            try {
                written.setDataSource(output.file.path)
                val tracks = SourceTracks.read(written, output.file.path)
                val found = listOf(tracks.video) + tracks.audio
                if (found.size != spans.size) {
                    throw TrimException("verify_failed", "Trimmed file has ${found.size} of ${spans.size} tracks")
                }
                for ((track, span) in found.zip(spans)) {
                    val lastUs = written.lastSample(track, tracks.durationUs)
                    if (lastUs == null || kotlin.math.abs(lastUs - span.lastUs) > MAX_DRIFT_US) {
                        throw TrimException("verify_failed", "Track $track ends at $lastUs instead of ${span.lastUs} us")
                    }
                }
                return mapOf(
                    "path" to output.file.path,
                    "sizeBytes" to output.file.length(),
                    "durationUs" to tracks.durationUs,
                )
            } finally {
                written.release()
            }
        }

        private fun checkCancelled() {
            if (cancelled.get()) throw TrimException("cancelled", "Trimming was cancelled")
        }
    }

    /** Answers keyframe questions through seeks, without reading the whole file. */
    private class KeyframeSource(val path: String) {
        private val extractor = MediaExtractor()

        init {
            try {
                extractor.setDataSource(path)
                extractor.selectTrack(SourceTracks.videoTrack(extractor))
            } catch (error: Exception) {
                extractor.release()
                throw error
            }
        }

        fun around(timeUs: Long): Map<String, Any?> {
            val atOrBefore = extractor.syncAtOrBefore(timeUs)?.timeUs
            val before = if (atOrBefore == timeUs) extractor.syncAtOrBefore(timeUs - 1)?.timeUs else atOrBefore
            return mapOf(
                "at" to atOrBefore?.takeIf { it == timeUs },
                "previous" to before?.coerceAtLeast(0L),
                "next" to extractor.syncAfter(timeUs),
            )
        }

        /** Null when the window holds more than [limit] keyframes. */
        fun within(fromUs: Long, toUs: Long, limit: Int): List<Long>? {
            val found = ArrayList<Long>()
            var time = extractor.syncAtOrBefore(fromUs)?.timeUs?.takeIf { it == fromUs }
                ?: extractor.syncAfter(fromUs)
            while (time != null && time <= toUs) {
                if (found.size == limit) return null
                found.add(time)
                time = extractor.syncAfter(time)
            }
            return found
        }

        fun close() = extractor.release()
    }

    private enum class Container(val muxerFormat: Int, val extension: String, val mimeType: String) {
        MP4(MediaMuxer.OutputFormat.MUXER_OUTPUT_MPEG_4, ".mp4", "video/mp4"),
        WEBM(MediaMuxer.OutputFormat.MUXER_OUTPUT_WEBM, ".webm", "video/webm"),
    }

    private class SourceTracks(
        val video: Int,
        val audio: List<Int>,
        val container: Container,
        val durationUs: Long,
        /** The first keyframe, which a range from zero starts on. */
        val firstUs: Long,
        /** How the copied picture will be shown, or null when unknown. */
        val copiedAspect: Double?,
        val rotation: Int,
        val location: Pair<Float, Float>?,
        val initialBufferBytes: Int,
    ) {
        companion object {
            fun videoTrack(extractor: MediaExtractor): Int {
                val tracks = (0 until extractor.trackCount).filter { extractor.mime(it).startsWith("video/") }
                return tracks.singleOrNull()
                    ?: throw TrimException("unsupported_video", "Expected one video track, found ${tracks.size}")
            }

            /** [extractor] must be newly opened, with no track selected. */
            fun read(extractor: MediaExtractor, path: String): SourceTracks {
                val video = videoTrack(extractor)
                val audio = (0 until extractor.trackCount).filter { extractor.mime(it).startsWith("audio/") }
                val container = container(extractor.mime(video), audio.map { extractor.mime(it) })
                val formats = (listOf(video) + audio).map(extractor::getTrackFormat)
                val metadata = Metadata.read(path)
                val durationUs = formats.maxOf { it.longOr(MediaFormat.KEY_DURATION, 0L) }
                    .takeIf { it > 0L } ?: metadata.durationUs
                if (durationUs <= 0L) throw TrimException("unreadable", "The video has no duration")
                val firstUs = firstKeyframe(extractor, video)
                return SourceTracks(
                    video,
                    audio,
                    container,
                    durationUs,
                    firstUs,
                    copiedAspect(formats.first(), container, metadata.rotation),
                    metadata.rotation,
                    metadata.location,
                    formats.maxOf { it.intOr(MediaFormat.KEY_MAX_INPUT_SIZE, 0) }.coerceIn(MIN_BUFFER_BYTES, MAX_SAMPLE_BYTES),
                )
            }

            /**
             * An edit list can hide the keyframe that the first shown picture
             * needs. A copy would bring the hidden part back, or lose the
             * pictures up to the next keyframe, so such a file is refused.
             */
            private fun firstKeyframe(extractor: MediaExtractor, video: Int): Long {
                extractor.selectTrack(video)
                try {
                    if (extractor.atEnd) throw TrimException("unreadable", "The video has no picture")
                    val firstUs = extractor.sampleTime
                    if (extractor.sampleFlags and MediaExtractor.SAMPLE_FLAG_SYNC == 0 || firstUs < -MAX_HIDDEN_US) {
                        throw TrimException("unsupported_video", "The first picture needs a hidden keyframe")
                    }
                    return firstUs
                } finally {
                    extractor.unselectTrack(video)
                }
            }

            /** Only the MP4 muxer of Android 12 and later stores a pixel shape. */
            private fun copiedAspect(format: MediaFormat, container: Container, rotation: Int): Double? {
                val width = format.intOr(MediaFormat.KEY_WIDTH, 0)
                val height = format.intOr(MediaFormat.KEY_HEIGHT, 0)
                if (width <= 0 || height <= 0) return null
                var aspect = width.toDouble() / height
                if (container == Container.MP4 && Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                    val across = format.intOr(MediaFormat.KEY_PIXEL_ASPECT_RATIO_WIDTH, 1)
                    val down = format.intOr(MediaFormat.KEY_PIXEL_ASPECT_RATIO_HEIGHT, 1)
                    if (across > 0 && down > 0) aspect *= across.toDouble() / down
                }
                return if (rotation % 180 == 0) aspect else 1 / aspect
            }

            /** The platform muxer's documented track support at each API level. */
            private fun container(video: String, audio: List<String>): Container {
                val container = when (video) {
                    MediaFormat.MIMETYPE_VIDEO_AVC,
                    MediaFormat.MIMETYPE_VIDEO_HEVC,
                    MediaFormat.MIMETYPE_VIDEO_MPEG4,
                    MediaFormat.MIMETYPE_VIDEO_H263,
                    -> Container.MP4
                    "video/av01" -> Container.MP4.takeIf {
                        Build.VERSION.SDK_INT >= Build.VERSION_CODES.UPSIDE_DOWN_CAKE
                    }
                    MediaFormat.MIMETYPE_VIDEO_VP8, MediaFormat.MIMETYPE_VIDEO_VP9 -> Container.WEBM
                    else -> null
                } ?: throw TrimException("unsupported_video", "Cannot copy $video without re-encoding")
                val audioSupported = when (container) {
                    Container.MP4 -> audio.all {
                        it == MediaFormat.MIMETYPE_AUDIO_AAC ||
                            it == MediaFormat.MIMETYPE_AUDIO_AMR_NB ||
                            it == MediaFormat.MIMETYPE_AUDIO_AMR_WB
                    }
                    Container.WEBM -> audio.size <= 1 && audio.all {
                        it == MediaFormat.MIMETYPE_AUDIO_VORBIS ||
                            it == MediaFormat.MIMETYPE_AUDIO_OPUS
                    }
                }
                if (!audioSupported) throw TrimException("unsupported_audio", "Cannot copy $audio without re-encoding")
                return container
            }
        }
    }

    private class Metadata(val durationUs: Long, val rotation: Int, val location: Pair<Float, Float>?) {
        companion object {
            private val LOCATION = Regex("""^([+-]\d+(?:\.\d+)?)([+-]\d+(?:\.\d+)?)""")

            fun read(path: String): Metadata {
                val retriever = MediaMetadataRetriever()
                try {
                    retriever.setDataSource(path)
                    fun number(key: Int) = retriever.extractMetadata(key)?.toLongOrNull() ?: 0L
                    val location = retriever.extractMetadata(MediaMetadataRetriever.METADATA_KEY_LOCATION)
                        ?.let(LOCATION::find)
                        ?.destructured
                        ?.let { (latitude, longitude) -> latitude.toFloat() to longitude.toFloat() }
                        ?.takeIf { (latitude, longitude) -> latitude in -90f..90f && longitude in -180f..180f }
                    return Metadata(
                        number(MediaMetadataRetriever.METADATA_KEY_DURATION) * 1000L,
                        number(MediaMetadataRetriever.METADATA_KEY_VIDEO_ROTATION).toInt(),
                        location,
                    )
                } finally {
                    retriever.release()
                }
            }
        }
    }

    private class TimeRange(val startUs: Long, val endUs: Long) {
        fun clampedLength(durationUs: Long) = (minOf(endUs, durationUs) - startUs).coerceAtLeast(0L)
    }

    private class Output(val file: File, val ranges: List<TimeRange>)

    /**
     * [baseUs] becomes the start of the range, and [seekUs] lands on its
     * keyframe. [lastVideoUs] is null when the range runs to the file's end.
     */
    private class RangePlan(
        val range: TimeRange,
        val baseUs: Long,
        val seekUs: Long,
        val endUs: Long,
        val lastVideoUs: Long?,
    )

    /** A keyframe, and the seek target that is known to land on it. */
    private class SyncPoint(val timeUs: Long, val seekUs: Long)

    /** What was written to one track, in output time. */
    private class TrackSpan {
        private var count = 0
        private var firstUs = Long.MAX_VALUE
        var lastUs = Long.MIN_VALUE
            private set

        fun add(timeUs: Long) {
            count++
            firstUs = minOf(firstUs, timeUs)
            lastUs = maxOf(lastUs, timeUs)
        }

        /** When the last sample is over, going by the average sample length. */
        val endUs: Long
            get() = if (count < 2) lastUs + 1 else lastUs + (lastUs - firstUs) / (count - 1)
    }

    private class TrimException(val code: String, message: String) : Exception(message)

    private companion object {
        const val CHANNEL = "com.privi.app/video_trim"
        const val TAG = "Privi"
        const val PROGRESS_INTERVAL_MS = 100L
        const val MAX_REORDER_SAMPLES = 64
        const val MIN_BUFFER_BYTES = 1024 * 1024
        const val MAX_SAMPLE_BYTES = 64 * 1024 * 1024
        const val MAX_OUTPUT_BYTES = 4_000_000_000L
        const val SPACE_MARGIN_BYTES = 64L * 1024 * 1024
        const val SEEK_SLACK_US = 1_000L
        const val SEEK_PREROLL_US = 80_000L
        const val SEEK_PREROLL_STEP_US = 20_000L
        const val SOUND_LEAD_US = 200_000L
        const val MAX_HIDDEN_US = 100_000L
        const val MAX_KEYFRAME_GAP_US = 3_600_000_000L
        const val MAX_DRIFT_US = 500_000L

        /** Sample times can be negative, so only the track index marks the end. */
        val MediaExtractor.atEnd: Boolean get() = sampleTrackIndex < 0

        /**
         * The last keyframe presented at or before [timeUs].
         *
         * Extractors round a container tick down to microseconds, and round
         * down again when seeking. Seeking to a keyframe's own reported time
         * therefore lands on the keyframe before it. With Opus sound, WebM
         * also aims up to 80 ms early. So aim later, and come closer while
         * that lands past the target. In an open GOP even the exact time may
         * land on a keyframe presented later; then look further back.
         */
        fun MediaExtractor.syncAtOrBefore(timeUs: Long): SyncPoint? {
            var ahead = SEEK_PREROLL_US + SEEK_SLACK_US
            while (true) {
                val target = (timeUs + ahead).coerceAtLeast(0L)
                seekTo(target, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
                if (!atEnd && sampleTime <= timeUs) return SyncPoint(sampleTime, target)
                if (target == 0L) return null
                ahead = when {
                    ahead > SEEK_SLACK_US -> ahead - SEEK_PREROLL_STEP_US
                    ahead > 0L -> 0L
                    ahead == 0L -> -SEEK_SLACK_US
                    else -> ahead * 2
                }
            }
        }

        /** The first keyframe presented after [timeUs]. */
        fun MediaExtractor.syncAfter(timeUs: Long): Long? {
            var ahead = SEEK_SLACK_US
            var next: Long
            while (true) {
                seekTo(timeUs + ahead, MediaExtractor.SEEK_TO_NEXT_SYNC)
                if (atEnd) return null
                next = sampleTime
                if (next > timeUs) break
                // Still on the frame at [timeUs], or a container that ignores
                // the seek direction. Look further ahead.
                ahead *= 2
                if (ahead > MAX_KEYFRAME_GAP_US) return null
            }
            // The step may have passed nearer keyframes.
            while (true) {
                val nearer = syncAtOrBefore(next - 1)?.timeUs ?: return next
                if (nearer <= timeUs) return next
                next = nearer
            }
        }

        /** When the last shown sample of [track] starts. */
        fun MediaExtractor.lastSample(track: Int, durationUs: Long): Long? {
            selectTrack(track)
            try {
                // WebM sound seeks forward, past the last sample when aimed at
                // the end, so come closer from there.
                var back = 0L
                do {
                    val target = (durationUs - back).coerceAtLeast(0L)
                    seekTo(target, MediaExtractor.SEEK_TO_PREVIOUS_SYNC)
                    back = maxOf(back * 2, SOUND_LEAD_US)
                } while (atEnd && target > 0L)
                var lastUs: Long? = null
                while (!atEnd) {
                    lastUs = maxOf(lastUs ?: sampleTime, sampleTime)
                    advance()
                }
                return lastUs
            } finally {
                unselectTrack(track)
            }
        }

        fun MediaExtractor.mime(track: Int): String =
            getTrackFormat(track).getString(MediaFormat.KEY_MIME).orEmpty()

        fun MediaFormat.longOr(key: String, fallback: Long) = if (containsKey(key)) getLong(key) else fallback

        fun MediaFormat.intOr(key: String, fallback: Int) = if (containsKey(key)) getInteger(key) else fallback

        fun <T> MethodCall.required(name: String): T =
            requireNotNull(argument<T>(name)) { "Missing trim argument: $name" }

        fun MethodCall.micros(name: String): Long = required<Number>(name).toLong()
    }
}
