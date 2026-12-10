package com.privi.app

import android.graphics.Bitmap
import android.graphics.BitmapFactory
import android.graphics.Matrix
import android.media.MediaMetadataRetriever
import android.media.ThumbnailUtils
import android.os.Build
import android.util.Size
import java.io.File
import java.io.ByteArrayOutputStream
import java.io.FileOutputStream

/** Extracts video poster frames using the same platform API as the system gallery. */
class ThumbnailHandler {
    fun extractVideoFrame(
        path: String,
        timeUs: Long,
        maxSize: Int,
        exact: Boolean = false,
        rotationQuarterTurns: Int = 0,
        quality: Int = 78,
    ): ByteArray? {
        val src = File(path)
        if (!src.exists() || src.length() <= 0L) return null
        var retriever: MediaMetadataRetriever? = null
        var frame: Bitmap? = null
        var scaled: Bitmap? = null
        var rotated: Bitmap? = null
        return try {
            retriever = MediaMetadataRetriever()
            retriever.setDataSource(path)
            val bounded = maxSize.coerceAtLeast(1)
            frame = decodeFrame(retriever, timeUs, bounded, exact) ?: return null
            scaled = scaleDown(frame, bounded)
            rotated = rotateBitmap(scaled, rotationQuarterTurns)
            encodeJpeg(rotated, quality, "Could not encode preview frame")
        } catch (e: Exception) {
            android.util.Log.w("Privi", "videoFrameAtTime: $e")
            null
        } finally {
            recycleDistinct(rotated, scaled, frame)
            try { retriever?.release() } catch (_: Exception) {}
        }
    }

    fun rotateImageBytes(
        bytes: ByteArray,
        rotationQuarterTurns: Int,
        quality: Int = 92,
    ): ByteArray? {
        if (bytes.isEmpty()) return null
        var decoded: Bitmap? = null
        var rotated: Bitmap? = null
        return try {
            decoded = BitmapFactory.decodeByteArray(bytes, 0, bytes.size) ?: return null
            rotated = rotateBitmap(decoded, rotationQuarterTurns)
            encodeJpeg(rotated, quality, "Could not encode rotated frame")
        } catch (e: Exception) {
            android.util.Log.w("Privi", "rotateImageBytes: $e")
            null
        } finally {
            recycleDistinct(rotated, decoded)
        }
    }

    private fun decodeFrame(
        retriever: MediaMetadataRetriever,
        timeUs: Long,
        maxSize: Int,
        exact: Boolean,
    ): Bitmap? {
        if (exact) {
            retriever.getFrameAtTime(timeUs, MediaMetadataRetriever.OPTION_CLOSEST)?.let {
                return it
            }
        }
        val option = MediaMetadataRetriever.OPTION_CLOSEST_SYNC
        if (!exact && Build.VERSION.SDK_INT >= Build.VERSION_CODES.O_MR1) {
            retriever.getScaledFrameAtTime(timeUs, option, maxSize, maxSize)?.let {
                return it
            }
        }
        return retriever.getFrameAtTime(timeUs, option) ?: retriever.frameAtTime
    }

    private fun rotateBitmap(src: Bitmap, quarterTurns: Int): Bitmap {
        val turns = ((quarterTurns % 4) + 4) % 4
        if (turns == 0) return src
        val matrix = Matrix().apply { postRotate(turns * 90f) }
        return Bitmap.createBitmap(src, 0, 0, src.width, src.height, matrix, true)
    }

    private fun encodeJpeg(bitmap: Bitmap, quality: Int, errorMessage: String): ByteArray {
        val output = ByteArrayOutputStream()
        if (!bitmap.compress(Bitmap.CompressFormat.JPEG, quality.coerceIn(50, 100), output)) {
            throw IllegalStateException(errorMessage)
        }
        return output.toByteArray()
    }

    private fun recycleDistinct(vararg bitmaps: Bitmap?) {
        val seen = HashSet<Bitmap>()
        for (bitmap in bitmaps) {
            if (bitmap != null && seen.add(bitmap) && !bitmap.isRecycled) {
                try {
                    bitmap.recycle()
                } catch (_: Exception) {
                }
            }
        }
    }
    /**
     * Extract a JPEG still from a local video file for vault grid thumbnails.
     *
     * Defers frame selection to the platform so the poster matches the built-in
     * system gallery/media browser (representative frame, or the video's embedded
     * thumbnail) instead of a custom seek heuristic:
     *  - API 29+: `ThumbnailUtils.createVideoThumbnail(File, Size, null)`
     *  - API 26–28: `MediaMetadataRetriever.getFrameAtTime()` (representative frame)
     *
     * Works on vault paths (.nomedia) that MediaStore no longer indexes after hide.
     */
    fun extractVideoThumbnail(path: String, destPath: String, maxSize: Int): Boolean {
        val src = File(path)
        if (!src.exists() || src.length() <= 0L) return false
        val dest = File(destPath)
        dest.parentFile?.mkdirs()
        if (dest.exists()) {
            try {
                dest.delete()
            } catch (_: Exception) {
            }
        }

        return try {
            val frame = decodeRepresentativeFrame(path, src, maxSize) ?: return false
            val scaled = scaleDown(frame, maxSize)
            if (scaled !== frame) {
                try {
                    frame.recycle()
                } catch (_: Exception) {
                }
            }

            FileOutputStream(dest).use { out ->
                scaled.compress(Bitmap.CompressFormat.JPEG, 78, out)
                out.flush()
            }
            try {
                scaled.recycle()
            } catch (_: Exception) {
            }
            dest.exists() && dest.length() > 0L
        } catch (e: Exception) {
            android.util.Log.w("Privi", "videoThumbnail: $e")
            if (dest.exists() && dest.length() == 0L) {
                try {
                    dest.delete()
                } catch (_: Exception) {
                }
            }
            false
        }
    }

    /**
     * The platform's representative frame — identical to what the system gallery
     * generates. `ThumbnailUtils.createVideoThumbnail` also prefers an embedded
     * thumbnail when the container has one.
     */
    private fun decodeRepresentativeFrame(path: String, src: File, maxSize: Int): Bitmap? {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            return try {
                ThumbnailUtils.createVideoThumbnail(src, Size(maxSize, maxSize), null)
            } catch (e: Exception) {
                android.util.Log.w("Privi", "createVideoThumbnail: $e")
                null
            }
        }
        var retriever: MediaMetadataRetriever? = null
        return try {
            retriever = MediaMetadataRetriever()
            retriever.setDataSource(path)
            // No-arg getFrameAtTime() — the representative frame the system uses.
            retriever.frameAtTime
        } catch (_: Exception) {
            null
        } finally {
            try {
                retriever?.release()
            } catch (_: Exception) {
            }
        }
    }

    private fun scaleDown(src: Bitmap, maxSize: Int): Bitmap {
        val w = src.width
        val h = src.height
        if (w <= 0 || h <= 0) return src
        val longest = maxOf(w, h)
        if (longest <= maxSize) return src
        val scale = maxSize.toFloat() / longest.toFloat()
        val nw = (w * scale).toInt().coerceAtLeast(1)
        val nh = (h * scale).toInt().coerceAtLeast(1)
        return try {
            Bitmap.createScaledBitmap(src, nw, nh, true)
        } catch (_: Exception) {
            src
        }
    }
}
