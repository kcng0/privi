"""Drive real Android input and inspect only redistributable fixture pixels.

The app registers complete actions over HTTP, then emits short logcat IDs.
Only the fenced logcat owner executes actions and publishes HTTP results.
A failed capture/assertion is returned to the integration test, never silently skipped.
"""
import argparse
import base64
import hashlib
import json
import os
import pathlib
import re
import signal
import subprocess
import tempfile
import threading
import time
import uuid
import xml.etree.ElementTree as ET
import zipfile
import zlib
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

from PIL import Image, ImageChops, ImageOps, UnidentifiedImageError

OUTPUT = pathlib.Path("build/playback-validation")
SERIAL = os.environ.get("ANDROID_SERIAL", "emulator-5554")
RESULTS = {}
ACTION_REQUESTS = {}
PENDING_REQUESTS = {}
DISPATCHED_IDS = set()
REGISTRATION_LOCK = threading.Lock()
TRANSPORT_ERRORS = []
MAX_ACTION_REQUEST_BYTES = 1024 * 1024
FAST_UI_SOURCE = r'''
package com.privi.validation;

import android.app.Activity;
import android.app.Instrumentation;
import android.app.UiAutomation;
import android.graphics.Rect;
import android.os.Bundle;
import android.os.SystemClock;
import android.util.Base64;
import android.util.Log;
import android.util.Xml;
import android.view.accessibility.AccessibilityNodeInfo;
import java.io.StringWriter;
import org.json.JSONArray;
import org.xmlpull.v1.XmlSerializer;

/** Temporary instrumentation targets only its own package, never Privi. */
public final class PriviSnapshotInstrumentation extends Instrumentation {
    private Bundle arguments;

    @Override public void onCreate(Bundle arguments) {
        super.onCreate(arguments);
        this.arguments = arguments == null ? new Bundle() : arguments;
        start();
    }

    private static String text(CharSequence value) {
        return value == null ? "" : value.toString();
    }

    private static void node(XmlSerializer xml, AccessibilityNodeInfo value, int index)
            throws Exception {
        // API33's legacy Dumper clips with Display.getSize(). Keep the public
        // AccessibilityNodeInfo bounds unchanged, including cutout/navigation areas.
        Rect bounds = new Rect();
        value.getBoundsInScreen(bounds);
        xml.startTag("", "node");
        xml.attribute("", "index", Integer.toString(index));
        xml.attribute("", "text", text(value.getText()));
        xml.attribute("", "content-desc", text(value.getContentDescription()));
        xml.attribute("", "resource-id", text(value.getViewIdResourceName()));
        xml.attribute("", "class", text(value.getClassName()));
        xml.attribute("", "package", text(value.getPackageName()));
        xml.attribute("", "enabled", Boolean.toString(value.isEnabled()));
        xml.attribute("", "clickable", Boolean.toString(value.isClickable()));
        xml.attribute("", "scrollable", Boolean.toString(value.isScrollable()));
        xml.attribute("", "bounds", bounds.toShortString());
        for (int i = 0; i < value.getChildCount(); i++) {
            AccessibilityNodeInfo child = value.getChild(i);
            if (child == null) continue;
            try {
                if (child.isVisibleToUser()) node(xml, child, i);
            } finally {
                child.recycle();
            }
        }
        xml.endTag("", "node");
    }

    @Override public void onStart() {
        Bundle result = new Bundle();
        int code = Activity.RESULT_CANCELED;
        AccessibilityNodeInfo root = null;
        JSONArray reads = new JSONArray();
        result.putLong("started_elapsed_ns", SystemClock.elapsedRealtimeNanos());
        try {
            long waitMs = Long.parseLong(arguments.getString("root_wait_ms", "2000"));
            if (waitMs < 0 || waitMs > 2000) {
                throw new IllegalArgumentException("root_wait_ms must be within 0..2000");
            }
            result.putLong("root_wait_ms", waitMs);
            long connecting = SystemClock.elapsedRealtimeNanos();
            result.putLong("connection_started_elapsed_ns", connecting);
            Log.i("PriviUiSnapshot", "connection-start elapsed_ns=" + connecting);
            UiAutomation automation = getUiAutomation();
            long connected = SystemClock.elapsedRealtimeNanos();
            result.putLong("connection_finished_elapsed_ns", connected);
            Log.i("PriviUiSnapshot", "connection-finished elapsed_ns=" + connected);
            if (automation == null) throw new IllegalStateException("UiAutomation unavailable");
            // A connected service does not mean the app's asynchronous
            // ViewRootImpl accessibility window registration has completed.
            // Keep this connection alive for bounded read-only root sampling.
            long deadline = SystemClock.uptimeMillis() + waitMs;
            do {
                long started = SystemClock.elapsedRealtimeNanos();
                try {
                    root = automation.getRootInActiveWindow();
                } finally {
                    long finished = SystemClock.elapsedRealtimeNanos();
                    reads.put(new JSONArray().put(started).put(finished).put(root != null));
                    Log.i("PriviUiSnapshot", "root-read elapsed_ns=" + started + ".."
                            + finished + " present=" + (root != null));
                }
                long remaining = deadline - SystemClock.uptimeMillis();
                if (root != null || remaining <= 0) break;
                SystemClock.sleep(Math.min(50, remaining));
            } while (true);
            if (root == null) {
                result.putString("status", "root-unavailable");
                result.putString("root_unavailable_reason", "no-active-root-within-read-only-budget");
            } else {
                result.putInt("root_window_id", root.getWindowId());
                StringWriter writer = new StringWriter();
                XmlSerializer xml = Xml.newSerializer();
                xml.setOutput(writer);
                xml.startDocument("UTF-8", true);
                xml.startTag("", "hierarchy");
                node(xml, root, 0);
                xml.endTag("", "hierarchy");
                xml.endDocument();
                result.putString("xml_base64", Base64.encodeToString(
                    writer.toString().getBytes("UTF-8"), Base64.NO_WRAP));
                result.putString("status", "snapshot");
            }
            code = Activity.RESULT_OK;
        } catch (Exception error) {
            result.putString("status", "error");
            result.putString("error", error.getClass().getName() + ": " + error.getMessage());
        } finally {
            if (root != null) root.recycle();
            result.putInt("root_read_attempts", reads.length());
            result.putString("root_reads_json", reads.toString());
            result.putLong("finished_elapsed_ns", SystemClock.elapsedRealtimeNanos());
            // API33 Instrumentation.finish disconnects UiAutomation before
            // finishInstrumentation returns these results to the shell.
            finish(code, result);
        }
    }
}
'''
RECOVERY = None
HELD_POINT = None
OUTPUT.mkdir(parents=True, exist_ok=True)


def adb(*args, **kwargs):
    kwargs.setdefault("timeout", 15)
    return subprocess.run(["adb", "-s", SERIAL, *args], check=True,
                          **kwargs)


def shell_text(*args):
    return adb("shell", *args, capture_output=True, text=True).stdout.strip()


def focus_from(windows):
    return next((line.strip() for line in windows.splitlines()
                 if "mCurrentFocus=" in line), "mCurrentFocus=<unavailable>")


def save_device_state(prefix):
    """Preserve the system failure; never dismiss or disable an ANR dialog."""
    commands = {
        "window": ["shell", "dumpsys", "window"],
        "activities": ["shell", "dumpsys", "activity", "activities"],
        "logcat": ["logcat", "-d", "-v", "threadtime"],
    }
    for name, arguments in commands.items():
        try:
            result = adb(*arguments, capture_output=True, text=True)
            (OUTPUT / f"{prefix}-{name}.txt").write_text(result.stdout)
        except Exception as error:
            (OUTPUT / f"{prefix}-{name}-error.txt").write_text(str(error))
    try:
        capture(f"{prefix}-screen")
    except Exception as error:
        (OUTPUT / f"{prefix}-screen-error.txt").write_text(str(error))


def save_graphics_state(prefix):
    """Observe wake/graphics state without changing renderer, power or frames."""
    commands = {
        "power": ["shell", "dumpsys", "power"],
        "display": ["shell", "dumpsys", "display"],
        "surfaceflinger": ["shell", "dumpsys", "SurfaceFlinger"],
        "threads": ["shell", "ps", "-T", "-A"],
        "gfxinfo-framestats": ["shell", "dumpsys", "gfxinfo", "com.privi.app", "framestats"],
    }
    report = {"captured_monotonic": time.monotonic(), "files": {}}
    for name, arguments in commands.items():
        path = OUTPUT / f"{prefix}-{name}.txt"
        try:
            result = adb(*arguments, capture_output=True, text=True, timeout=2)
            path.write_text(result.stdout)
            report["files"][name] = path.name
        except Exception as error:
            path.write_text(f"{type(error).__name__}: {error}")
            report["files"][name] = {"file": path.name, "error": str(error)}
    (OUTPUT / f"{prefix}-graphics.json").write_text(json.dumps(report, indent=2))


def preflight():
    """Require a usable disposable emulator before installing the tested app."""
    report = {"serial": SERIAL, "samples": [], "ready": False}
    deadline = time.monotonic() + 120
    try:
        # Preserve first-boot failures even when a later attempt becomes ready.
        save_device_state("preflight-initial")
        report["features"] = shell_text("pm", "list", "features").splitlines()
        report["pip_feature"] = shell_text("pm", "has-feature", "android.software.picture_in_picture")
        if report["pip_feature"] != "true":
            raise RuntimeError("Emulator does not expose the required real PiP feature")
        while time.monotonic() < deadline:
            boot = shell_text("getprop", "sys.boot_completed")
            animation = shell_text("getprop", "init.svc.bootanim")
            report["samples"].append({"boot_completed": boot, "boot_animation": animation})
            if boot == "1" and animation in ("", "stopped"):
                break
            time.sleep(1)
        else:
            raise TimeoutError("Android boot did not complete within preflight deadline")
        resolved = shell_text("cmd", "package", "resolve-activity", "--brief",
                              "-a", "android.intent.action.MAIN", "-c", "android.intent.category.HOME")
        component = next((line.strip() for line in reversed(resolved.splitlines())
                          if re.fullmatch(r"[A-Za-z0-9_.]+/[A-Za-z0-9_.$]+", line.strip())), None)
        if component is None or component.startswith("android/"):
            raise RuntimeError(f"No unambiguous HOME Activity: {resolved}")
        package = component.split("/", 1)[0]
        report["home_component"] = component
        adb("shell", "input", "keyevent", "224")
        adb("shell", "wm", "dismiss-keyguard")
        report["home_start"] = shell_text("am", "start", "-W", "-a", "android.intent.action.MAIN",
                                           "-c", "android.intent.category.HOME", "-n", component)
        stable_since = None
        while time.monotonic() < deadline:
            windows = shell_text("dumpsys", "window")
            activities = shell_text("dumpsys", "activity", "activities")
            focus = focus_from(windows)
            resumed = [line.strip() for line in activities.splitlines()
                       if "mResumedActivity" in line or "topResumedActivity" in line]
            report["samples"].append({"focus": focus, "resumed": resumed})
            if "Application Not Responding:" in windows or "Application Error:" in windows:
                raise RuntimeError(f"System error dialog blocks preflight: {focus}")
            home_ready = package + "/" in focus and any(package + "/" in line for line in resumed)
            if home_ready:
                if stable_since is None:
                    stable_since = time.monotonic()
                if time.monotonic() - stable_since >= 8:
                    break
            else:
                stable_since = None
            time.sleep(1)
        else:
            raise TimeoutError("HOME did not retain focus/resume for 8 seconds before deadline")
        # A responsive accessibility hierarchy is independent of mere boot props.
        remote_xml = "/sdcard/privi-playback-preflight.xml"
        try:
            report["ui_dump"] = shell_text("uiautomator", "dump", remote_xml)
            hierarchy = shell_text("cat", remote_xml)
            (OUTPUT / "preflight-ui.xml").write_text(hierarchy)
            root = ET.fromstring(hierarchy)
            if not any(node.get("package") == package for node in root.iter("node")):
                raise RuntimeError("Responsive HOME hierarchy is missing its resolved launcher package")
        finally:
            adb("shell", "rm", "-f", remote_xml)
        # Reject a dialog or focus loss which arose while obtaining the hierarchy.
        final_windows = shell_text("dumpsys", "window")
        if package + "/" not in focus_from(final_windows) or "Application Not Responding:" in final_windows:
            raise RuntimeError("HOME lost focus or entered ANR during hierarchy inspection")
        report["ready"] = True
        print(f"Emulator preflight ready: {component}; PiP=true; stable HOME focus and responsive hierarchy", flush=True)
    except Exception as error:
        report["error"] = f"{type(error).__name__}: {error}"
        raise
    finally:
        (OUTPUT / "preflight.json").write_text(json.dumps(report, indent=2))
        save_device_state("preflight-final")


def composition_timeout(deadline, maximum):
    remaining = deadline - time.monotonic()
    if remaining <= 0:
        raise TimeoutError("Surface composition sampling deadline expired")
    return min(maximum, remaining)


def action_window(request, *, deadline=None):
    started = time.monotonic()
    windows = (shell_text("dumpsys", "window") if deadline is None else
               adb("shell", "dumpsys", "window", capture_output=True, text=True,
                   timeout=composition_timeout(deadline, 2)).stdout.strip())
    finished = time.monotonic()
    (OUTPUT / f"{request['id']}-window.txt").write_text(windows)
    focus = focus_from(windows)
    if "Application Not Responding:" in windows or "Application Error:" in windows:
        capture(f"{request['id']}-blocked", timeout=15 if deadline is None else
                composition_timeout(deadline, 5))
        raise RuntimeError(f"Android ANR/crash dialog is visible: {focus}")
    # Raw PiP composition intentionally has HOME focused. All touch/fullscreen
    # content assertions must target the real foreground Privi Activity.
    if request["op"] != "screenshot" and "com.privi.app/" not in focus:
        capture(f"{request['id']}-blocked", timeout=15 if deadline is None else
                composition_timeout(deadline, 5))
        raise RuntimeError(f"Privi is not the focused Android window: {focus}")
    return {"android_foreground_window": focus, **({
        "window_started_monotonic": started,
        "window_finished_monotonic": finished,
    } if deadline is not None else {})}


def persist():
    temporary = OUTPUT / "device-evidence.tmp"
    temporary.write_text(json.dumps(RESULTS, indent=2))
    temporary.replace(OUTPUT / "device-evidence.json")


def valid_action_id(value):
    return isinstance(value, str) and len(value) <= 64 and re.fullmatch(r"action-[1-9][0-9]*", value)


def transport_error(message, identifier=None):
    with REGISTRATION_LOCK:
        TRANSPORT_ERRORS.append({"id": identifier, "error": message, "monotonic": time.monotonic()})
        (OUTPUT / "device-action-transport-errors.json").write_text(json.dumps(TRANSPORT_ERRORS, indent=2))


class Handler(BaseHTTPRequestHandler):
    def reply(self, status, value):
        body = json.dumps(value).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def do_GET(self):
        if self.path == "/health":
            value = {"engine": "libvlc", "capture": "adb-screencap"}
        elif self.path.startswith("/result/"):
            value = RESULTS.get(self.path.removeprefix("/result/"))
        else:
            value = None
        self.reply(200 if value is not None else 404, value)

    def do_POST(self):
        # HTTP threads only register bytes. They must never call ADB, inspect a
        # window or execute an action; dispatch remains on the logcat thread.
        if self.path != "/action":
            self.reply(404, {"error": "Unknown registration endpoint"})
            return
        identifier = None
        status = 400
        try:
            lengths = self.headers.get_all("Content-Length", [])
            if not lengths:
                status = 411
                raise ValueError("Content-Length is required")
            if len(lengths) != 1 or not re.fullmatch(r"[0-9]+", lengths[0]):
                raise ValueError("Invalid Content-Length")
            size = int(lengths[0])
            if size > MAX_ACTION_REQUEST_BYTES:
                status = 413
                raise ValueError(f"Action request exceeds {MAX_ACTION_REQUEST_BYTES} UTF-8 bytes")
            if size == 0 or self.headers.get("Transfer-Encoding"):
                raise ValueError("A nonempty fixed-length UTF-8 JSON body is required")
            if self.headers.get_content_type() != "application/json":
                status = 415
                raise ValueError("Content-Type must be application/json")
            self.connection.settimeout(3)
            raw = self.rfile.read(size)
            if len(raw) != size:
                raise ValueError("Incomplete action registration body")

            def unique_object(pairs):
                value = {}
                for key, item in pairs:
                    if key in value:
                        raise ValueError(f"Duplicate JSON key: {key}")
                    value[key] = item
                return value

            def invalid_constant(value):
                raise ValueError(f"Non-finite JSON number: {value}")

            request = json.loads(raw.decode("utf-8"), object_pairs_hook=unique_object,
                                 parse_constant=invalid_constant)
            if not isinstance(request, dict) or not valid_action_id(request.get("id")):
                raise ValueError("Action ID must be action-N with a positive decimal N and at most 64 characters")
            identifier = request["id"]
            if request.get("op") not in ("tap", "down", "up", "capture", "screenshot"):
                raise ValueError("Unknown registered action operation")
            if "surfaceComposition" in request and not isinstance(request["surfaceComposition"], bool):
                raise ValueError("surfaceComposition must be a boolean")
            if request.get("surfaceComposition") and request["op"] not in ("capture", "screenshot"):
                raise ValueError("surfaceComposition is only available for image capture")
            with REGISTRATION_LOCK:
                if identifier in ACTION_REQUESTS or identifier in DISPATCHED_IDS:
                    status = 409
                    raise ValueError("Action ID is already registered or dispatched")
                ACTION_REQUESTS[identifier] = request
                PENDING_REQUESTS[identifier] = request
                temporary = OUTPUT / "device-action-requests.tmp"
                temporary.write_text(json.dumps(ACTION_REQUESTS, indent=2))
                temporary.replace(OUTPUT / "device-action-requests.json")
        except Exception as error:
            if isinstance(error, TimeoutError):
                status = 408
            elif not isinstance(error, (ValueError, UnicodeError)):
                status = 500
            message = f"{type(error).__name__}: {error}"
            transport_error(message, identifier)
            self.reply(status, {"id": identifier, "registered": False, "error": message})
            return
        self.reply(201, {"id": identifier, "registered": True})

    def log_message(self, *_args):
        pass


def wake_and_return():
    adb("shell", "input", "keyevent", "224")
    adb("shell", "wm", "dismiss-keyguard")
    adb("shell", "am", "start", "-n", "com.privi.app/.MainActivity")


def recover_after_failure():
    print("Screen-off acknowledgement timed out; waking for failed-test cleanup", flush=True)
    wake_and_return()


def capture(name, *, timeout=15):
    if not re.fullmatch(r"[A-Za-z0-9_.-]+", name):
        raise ValueError("Invalid screenshot name")
    path = OUTPUT / f"{name}.png"
    with path.open("wb") as target:
        adb("exec-out", "screencap", "-p", stdout=target, timeout=timeout)
    with Image.open(path) as source:
        image = source.convert("RGB")
    return path, image


def capture_burst(name, *, count=6, timeout=15):
    """Sample the display quickly. Guest PNG encoding alone can take seconds."""
    remote = "/data/local/tmp/privi-burst"
    script = (f"for i in $(seq {count}); do read before idle < /proc/uptime; "
              f"screencap {remote}-$i.raw || exit 1; read after idle < /proc/uptime; "
              f"echo $before $after; sleep .1; done")
    frames = []
    try:
        lines = adb("shell", script, capture_output=True, text=True, timeout=timeout).stdout.splitlines()
        if len(lines) != count:
            raise RuntimeError("Display burst is missing guest times")
        for index, line in enumerate(lines, 1):
            before, after = line.split()
            raw = adb("exec-out", "cat", f"{remote}-{index}.raw", capture_output=True, timeout=15).stdout
            width, height = (int.from_bytes(raw[offset:offset + 4], "little") for offset in (0, 4))
            size = width * height * 4
            if not size or len(raw) < size + 12:
                raise RuntimeError("Display burst frame is incomplete")
            image = Image.frombytes("RGBA", (width, height), raw[len(raw) - size:]).convert("RGB")
            path = OUTPUT / f"{name}-{index:02d}.png"
            image.save(path)
            frames.append((path, image, before, after))
    finally:
        adb("shell", f"rm -f {remote}-*.raw")
    return frames


def controls_drawn(image, video_bounds):
    """Portrait controls draw bright icons in the black area below the video."""
    area = image.crop((0, video_bounds[3] + 2, image.width, image.height)).convert("L")
    return sum(area.histogram()[129:]) >= area.width * area.height * .01


def fixture_signature(image, bounds):
    # The external testsrc2 corpus contains broad vivid colour bands. Sparse
    # pink/teal lock controls are not video, even when their bounding box is tall.
    area = image.crop(bounds).convert("HSV").resize((160, 160))
    hues = [0] * 12
    coloured = 0
    for hue, saturation, value in area.getdata():
        if saturation > 60 and value > 70:
            coloured += 1
            hues[min(11, hue * 12 // 256)] += 1
    total = area.width * area.height
    return {"vivid_fraction": coloured / total,
            "vivid_hue_bands": sum(count > total * .01 for count in hues)}


def content_bounds(image, viewport):
    # testsrc2 has strongly saturated colour bars throughout its display area.
    # Black letterboxing, white HUD text and the grey navigation bar do not count.
    box = tuple(round(value) for value in viewport)
    area = image.crop(box)
    red, green, blue = area.split()
    maximum = ImageChops.lighter(ImageChops.lighter(red, green), blue)
    minimum = ImageChops.darker(ImageChops.darker(red, green), blue)
    mask = ImageChops.multiply(
        ImageChops.subtract(maximum, minimum).point(lambda value: 255 if value > 45 else 0),
        maximum.point(lambda value: 255 if value > 70 else 0),
    )
    xs = [x for x in range(mask.width)
          if mask.crop((x, 0, x + 1, mask.height)).histogram()[255] >= max(3, mask.height * .01)]
    ys = [y for y in range(mask.height)
          if mask.crop((0, y, mask.width, y + 1)).histogram()[255] >= max(3, mask.width * .01)]
    if not xs or not ys:
        raise AssertionError("No actual synthetic video pixels in native screenshot")
    bounds = (box[0] + xs[0], box[1] + ys[0], box[0] + xs[-1] + 1, box[1] + ys[-1] + 1)
    signature = fixture_signature(image, bounds)
    if signature["vivid_fraction"] < .20 or signature["vivid_hue_bands"] < 4:
        raise AssertionError(f"No actual testsrc video: insufficient broad fixture colours {signature}")
    return bounds


def changed_content(previous, image, roi):
    before, after = previous.crop(roi), image.crop(roi)
    difference = ImageChops.difference(before, after)
    changed = ImageChops.lighter(ImageChops.lighter(*difference.split()[:2]),
                                difference.split()[2]).point(lambda value: 255 if value > 18 else 0)
    fraction = changed.histogram()[255] / (changed.width * changed.height)
    cells = 0
    for x in range(4):
        for y in range(4):
            tile = changed.crop((x * changed.width // 4, y * changed.height // 4,
                                 (x + 1) * changed.width // 4, (y + 1) * changed.height // 4))
            if tile.histogram()[255] / (tile.width * tile.height) > .005:
                cells += 1
    return fraction, cells


def is_motion(fraction, cells):
    return fraction >= .005 and cells >= 3


def seconds_until_picture_moves(frames, video_bounds):
    """Time the burned-in frame clock, which the player controls never cover."""
    left, top, right, bottom = video_bounds
    clock = (left + 4, top + 4, left + (right - left) // 2, top + (bottom - top) // 10)
    first = frames[0][1].crop(clock)
    for _, image, before, _ in frames[1:]:
        fraction, _ = changed_content(first, image.crop(clock), (0, 0, *first.size))
        if fraction >= .005:
            return round(float(before) - float(frames[0][2]), 2)
    return None


def resample_motion(name, previous, viewport, bounds, roi):
    """Separate a frozen surface from two samples of the same looped frame.

    The looping three-second fixtures hold their last frame while the input
    reopens, and one capture pair takes about one loop. Both samples can then
    show that frame during healthy playback. These uneven, bounded delays span
    the hold; a frozen surface still matches every sample and fails.
    """
    fraction, cells, samples = 0, 0, []
    for index, delay in enumerate((.4, .7, 1.1), 1):
        time.sleep(delay)
        path, image = capture(f"{name}-motion-{index}", timeout=3)
        current = content_bounds(image, viewport)
        if max(abs(a - b) for a, b in zip(bounds, current)) > 2:
            raise AssertionError("Video bounds changed between motion samples")
        fraction, cells = changed_content(previous, image, roi)
        samples.append({"screenshot": path.name, "changed_fraction": fraction,
                        "changed_tiles_of_16": cells})
        if is_motion(fraction, cells):
            break
    return fraction, cells, samples


def inspect_capture(request, *, captured=None, captured_monotonic=None):
    path, image = captured if captured is not None else capture(request["name"])
    if request["op"] == "screenshot":
        return {"screenshot": path.name, "screen_size": image.size,
                "inspection": "raw-composition-for-review"}
    if request.get("expectNoVideo"):
        # The lock UI may contain one accent colour. The synthetic source has
        # several vivid hue bands; do not confuse a lock button with a leak.
        area = image.crop(tuple(round(v) for v in request["viewport"]))
        hues = [0] * 12
        for hue, saturation, value in area.convert("HSV").resize((120, 120)).getdata():
            if saturation > 60 and value > 70:
                hues[min(11, hue * 12 // 256)] += 1
        bands = sum(count > 120 * 120 * .008 for count in hues)
        if bands >= 4:
            raise AssertionError(f"Locked screen still contains synthetic video colours ({bands} hue bands)")
        return {"screenshot": path.name, "visible_vivid_hue_bands": bands,
                "private_fixture_hidden": True}
    viewport = request.get("viewport", [0, 0, *image.size])
    bounds = content_bounds(image, viewport)
    left, top, right, bottom = bounds
    width, height = right - left, bottom - top
    result = {"screenshot": path.name, "screen_size": image.size, "video_bounds": bounds,
              "video_aspect_ratio": width / height,
              "captured_monotonic": time.monotonic() if captured_monotonic is None else captured_monotonic,
              "fixture_signature": fixture_signature(image, bounds)}
    if "aspect" in request:
        expected = request["aspect"]
        if abs(width / height - expected) > max(.02, expected * .025):
            raise AssertionError(f"Native content ratio {width / height:.4f}, fixture expects {expected:.4f}")
    if "physicalSize" in request:
        expected_width, expected_height = request["physicalSize"]
        if abs(width - expected_width) > 4 or abs(height - expected_height) > 4:
            raise AssertionError(f"Original video is {width}x{height} physical pixels; fixture expects {expected_width}x{expected_height}")
    if "compareTo" in request:
        prior = RESULTS[request["compareTo"]]
        if not prior["ok"]:
            raise AssertionError("Previous frame capture failed")
        if tuple(prior["video_bounds"]) != bounds:
            # A 2px decoder border fluctuation is harmless; a layout change is not motion.
            if max(abs(a - b) for a, b in zip(prior["video_bounds"], bounds)) > 2:
                raise AssertionError("Video bounds changed between motion samples")
        with Image.open(OUTPUT / prior["screenshot"]) as source:
            previous = source.convert("RGB")
        # Keep only the central video interior: no 2x badge, top bar, seek bar,
        # bottom controls or subtitle band can satisfy the frame-change check.
        roi = (round(left + width * .12), round(top + height * .28),
               round(right - width * .12), round(top + height * .70))
        fraction, cells = changed_content(previous, image, roi)
        expectation = request.get("expect", "motion")
        if expectation == "motion" and not is_motion(fraction, cells):
            fraction, cells, result["motion_resamples"] = resample_motion(
                request["name"], previous, viewport, bounds, roi)
        result.update({"content_roi": roi, "changed_fraction": fraction,
                       "changed_tiles_of_16": cells,
                       "sample_interval_seconds": result["captured_monotonic"] - prior["captured_monotonic"]})
        if expectation == "motion" and not is_motion(fraction, cells):
            raise AssertionError(f"Native video appears frozen: {fraction:.5f} changed, {cells}/16 content tiles")
        if expectation == "static" and fraction > .002:
            raise AssertionError(f"Paused native video moved: {fraction:.5f} changed")
    return result


def capture_surface_composition(request, deadline):
    """Observe PNG then raw layers on the same ADB owner, without UI/frame input."""
    prefix = request["id"] + "-surface-composition"
    layers = OUTPUT / f"{prefix}-surfaceflinger.txt"
    report = {"order": ["png", "surfaceflinger", "pixel-inspection"],
              "window_dump": f"{request['id']}-window.txt",
              "screenshot": request["name"] + ".png", "surfaceflinger_dump": layers.name,
              "host_deadline_monotonic": deadline, "png_started_monotonic": time.monotonic()}
    captured, primary_error, diagnostic_error = None, None, None
    try:
        captured = capture(request["name"], timeout=composition_timeout(deadline, 5))
    except Exception as error:
        primary_error = error
        report["png_error"] = f"{type(error).__name__}: {error}"
    report["png_finished_monotonic"] = time.monotonic()
    report["surfaceflinger_started_monotonic"] = time.monotonic()
    try:
        with layers.open("wb") as target:
            result = adb("shell", "dumpsys", "SurfaceFlinger", stdout=target, stderr=subprocess.PIPE,
                         timeout=composition_timeout(deadline, 2))
        (OUTPUT / f"{prefix}-stderr.txt").write_bytes(result.stderr)
        report["surfaceflinger_bytes"] = layers.stat().st_size
        if not report["surfaceflinger_bytes"]:
            raise RuntimeError("SurfaceFlinger returned an empty diagnostic dump")
    except Exception as error:
        diagnostic_error = error
        report["surfaceflinger_error"] = f"{type(error).__name__}: {error}"
        stderr = getattr(error, "stderr", None)
        if stderr:
            report["surfaceflinger_stderr"] = stderr.decode("utf-8", errors="replace") if isinstance(stderr, bytes) else stderr
    report["surfaceflinger_finished_monotonic"] = time.monotonic()
    result = None
    if captured is not None:
        try:
            result = inspect_capture(request, captured=captured,
                                     captured_monotonic=report["png_finished_monotonic"])
        except Exception as error:
            primary_error = error
            report["pixel_inspection_error"] = f"{type(error).__name__}: {error}"
    report["finished_monotonic"] = time.monotonic()
    try:
        (OUTPUT / f"{prefix}.json").write_text(json.dumps(report, indent=2))
    except Exception as error:
        diagnostic_error = error
        # If disk persistence fails, retain the diagnostic error in the runner
        # output while preserving any earlier PNG/pixel failure as primary.
        print(json.dumps({"surface_composition": report,
                          "diagnostic_save_error": f"{type(error).__name__}: {error}"}), flush=True)
    if primary_error is not None:
        raise primary_error
    if diagnostic_error is not None:
        raise RuntimeError(f"Surface composition diagnostics failed: {prefix}: {diagnostic_error}") from diagnostic_error
    return {**result, "surface_composition": report}


def perform(request, *, deadline=None):
    global HELD_POINT
    operation = request["op"]
    if operation in ("capture", "screenshot"):
        if request.get("graphicsDiagnostics"):
            save_graphics_state(request["id"] + "-before-capture")
        if request.get("surfaceComposition"):
            return capture_surface_composition(request, deadline if deadline is not None else time.monotonic() + 10)
        return inspect_capture(request)
    x, y = (round(value) for value in request["point"])
    if operation == "tap":
        adb("shell", "input", "tap", str(x), str(y))
    elif operation == "down":
        if HELD_POINT is not None:
            raise AssertionError("An earlier Android DOWN is still held")
        adb("shell", "input", "motionevent", "DOWN", str(x), str(y))
        HELD_POINT = (x, y)
    elif operation == "up":
        if HELD_POINT is None:
            raise AssertionError("Android UP has no matching DOWN")
        adb("shell", "input", "motionevent", "UP", str(x), str(y))
        HELD_POINT = None
    else:
        raise ValueError(f"Unknown native action {operation}")
    return {"android_input": operation, "physical_point": [x, y], "monotonic": time.monotonic()}


def dispatch_action(identifier):
    """Called only by the fenced logcat owner, never by an HTTP handler."""
    global HELD_POINT
    if not valid_action_id(identifier):
        message = f"Invalid action marker ID: {identifier!r}"
        transport_error(message)
        raise ValueError(message)
    with REGISTRATION_LOCK:
        request = PENDING_REQUESTS.pop(identifier, None)
        DISPATCHED_IDS.add(identifier)
    if request is None:
        message = "Action marker has no pending registration (missing or already dispatched)"
        transport_error(message, identifier)
        value = {"ok": False, "request": {"id": identifier}, "error": message}
    else:
        try:
            # This opt-in leaves half of the existing 20s client deadline for
            # registration/transport and pixel inspection; it never extends it.
            deadline = time.monotonic() + 10 if request.get("surfaceComposition") else None
            window = action_window(request, deadline=deadline)
            value = {"ok": True, "request": request, **window, **perform(request, deadline=deadline)}
        except Exception as error:
            value = {"ok": False, "request": request, "error": f"{type(error).__name__}: {error}"}
            if (request["op"] in ("capture", "screenshot") and not request.get("graphicsDiagnostics")
                    and not request.get("surfaceComposition")):
                save_graphics_state(identifier + "-failed-capture")
            if request["op"] == "up" and HELD_POINT is not None:
                # Release held input after a failed focus/ANR assertion without
                # dismissing the dialog or turning that failure green.
                try:
                    adb("shell", "input", "motionevent", "UP", *(str(v) for v in HELD_POINT))
                    HELD_POINT = None
                except Exception as cleanup_error:
                    value["release_error"] = str(cleanup_error)
    RESULTS[identifier] = value
    persist()
    print(json.dumps({"id": identifier, **value}), flush=True)


def stop(*_args):
    raise SystemExit(0)


class StaleSnapshotError(TimeoutError):
    pass


class ReleaseSmoke:
    """Public APK UI only: no VM service, private files or credential bypass."""

    def __init__(self):
        self.sequence = 0
        self.events = []
        self.last_video = None
        self.screenshots_required = False
        self.gallery_permission_granted = False
        self.fast_ui_temp = None
        self.fast_ui_package = None
        self.transient_snapshot = None
        self.controls_png_review = []

    def note(self, event, **values):
        self.events.append({"event": event, "monotonic": time.monotonic(), **values})
        (OUTPUT / "release-smoke-events.json").write_text(json.dumps(self.events, indent=2))
        print(json.dumps(self.events[-1]), flush=True)

    def prepare_fast_ui(self):
        sdk = pathlib.Path(os.environ.get("ANDROID_SDK_ROOT") or os.environ.get("ANDROID_HOME")
                           or "/usr/local/lib/android/sdk")
        platform = sdk / "platforms/android-33"
        android = platform / "android.jar"
        tools = sorted((sdk / "build-tools").glob("*/d8"),
                       key=lambda path: tuple(int(v) for v in re.findall(r"\d+", path.parent.name)))
        if not android.is_file() or not tools:
            raise RuntimeError("API33 snapshot helper SDK/build-tools are unavailable")
        build_tools = tools[-1].parent
        if not all((build_tools / name).is_file() for name in ("aapt2", "zipalign", "apksigner")):
            raise RuntimeError("Snapshot helper APK packaging tools are unavailable")
        if shell_text("getprop", "ro.build.version.sdk") != "33":
            raise RuntimeError("The snapshot helper requires the declared API33 validation device")
        self.fast_ui_temp = tempfile.TemporaryDirectory(prefix="privi-ui-snapshot-")
        directory = pathlib.Path(self.fast_ui_temp.name)
        source = directory / "PriviSnapshotInstrumentation.java"
        source.write_text(FAST_UI_SOURCE)
        classes, dex = directory / "classes", directory / "dex"
        classes.mkdir()
        dex.mkdir()
        package = "com.privi.validation.snapshot.p" + uuid.uuid4().hex
        manifest = directory / "AndroidManifest.xml"
        manifest.write_text(f'''<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="{package}">
  <uses-sdk android:minSdkVersion="33" android:targetSdkVersion="33" />
  <application android:testOnly="true" android:hasCode="true" android:label="Temporary UI snapshot" />
  <instrumentation android:name="com.privi.validation.PriviSnapshotInstrumentation" android:targetPackage="{package}" />
</manifest>''')
        unsigned, aligned, apk = (directory / name for name in ("unsigned.apk", "aligned.apk", "snapshot.apk"))
        keystore = directory / "snapshot.p12"
        environment = {**os.environ, "PRIVI_UI_KEY_PASS": uuid.uuid4().hex}
        commands = [
            ["javac", "--release", "8", "-classpath", str(android),
             "-d", str(classes), str(source)],
            [str(tools[-1]), "--min-api", "33", "--lib", str(android), "--output", str(dex),
             str(classes / "com/privi/validation/PriviSnapshotInstrumentation.class")],
            [str(build_tools / "aapt2"), "link", "-I", str(android), "--manifest", str(manifest),
             "-o", str(unsigned)],
        ]
        log = OUTPUT / "release-ui-helper-setup.log"

        def run(command):
            with log.open("a") as stream:
                stream.write(json.dumps(command) + "\n")
            try:
                result = subprocess.run(command, env=environment, capture_output=True, text=True, timeout=45)
            except Exception as error:
                with log.open("a") as stream:
                    stream.write(f"{type(error).__name__}: {error}\n")
                raise
            with log.open("a") as stream:
                stream.write(result.stdout + result.stderr)
            result.check_returncode()

        for command in commands:
            run(command)
        with zipfile.ZipFile(unsigned, "a") as archive:
            archive.write(dex / "classes.dex", "classes.dex")
        run([str(build_tools / "zipalign"), "-f", "4", str(unsigned), str(aligned)])
        run(["keytool", "-genkeypair", "-keystore", str(keystore), "-storetype", "PKCS12",
             "-storepass:env", "PRIVI_UI_KEY_PASS", "-keypass:env", "PRIVI_UI_KEY_PASS", "-alias", "snapshot",
             "-dname", "CN=Temporary Privi UI snapshot", "-keyalg", "RSA", "-keysize", "2048", "-validity", "1"])
        run([str(build_tools / "apksigner"), "sign", "--ks", str(keystore), "--ks-key-alias", "snapshot",
             "--ks-pass", "env:PRIVI_UI_KEY_PASS", "--key-pass", "env:PRIVI_UI_KEY_PASS",
             "--out", str(apk), str(aligned)])
        run([str(build_tools / "apksigner"), "verify", "--verbose", str(apk)])
        if f"package:{package}" in shell_text("pm", "list", "packages", package).splitlines():
            raise RuntimeError("Temporary snapshot package already exists; refusing to replace it")
        self.fast_ui_package = package
        installed = adb("install", "-t", "--no-streaming", str(apk), capture_output=True, text=True, timeout=60)
        with log.open("a") as stream:
            stream.write(installed.stdout + installed.stderr)
        if f"package:{package}" not in shell_text("pm", "list", "packages", package).splitlines():
            raise RuntimeError("Temporary snapshot helper installation was not confirmed")
        self.note("fast-ui-helper-ready", api=33, package=package, d8=str(tools[-1]),
                  source_sha256=hashlib.sha256(source.read_bytes()).hexdigest(),
                  apk_sha256=hashlib.sha256(apk.read_bytes()).hexdigest())

    def close_fast_ui(self):
        try:
            if self.fast_ui_package:
                package = self.fast_ui_package
                if f"package:{package}" in shell_text("pm", "list", "packages", package).splitlines():
                    adb("uninstall", package, capture_output=True, text=True)
                if f"package:{package}" in shell_text("pm", "list", "packages", package).splitlines():
                    raise RuntimeError("Temporary snapshot helper package cleanup failed")
        finally:
            if self.fast_ui_temp:
                self.fast_ui_temp.cleanup()

    def fast_ui(self, label, *, deadline=None):
        if not self.fast_ui_package:
            raise RuntimeError("No prepared API33 snapshot helper; slow dump fallback is forbidden")
        self.sequence += 1
        prefix = f"release-ui-{self.sequence:03d}-{label}"
        started = time.monotonic()
        timeout = min(10, deadline - started) if deadline is not None else 10
        if timeout <= 0:
            raise TimeoutError("Transient controls snapshot deadline expired")
        # The original host controls deadline includes process startup, root
        # sampling and shell results. Reserve startup/return time, never extend it.
        root_wait_ms = min(2000, max(0, int((timeout - 1) * 1000)))
        try:
            result = adb("shell", "am", "instrument", "-w", "-r",
                         "-e", "root_wait_ms", str(root_wait_ms),
                         self.fast_ui_package + "/com.privi.validation.PriviSnapshotInstrumentation",
                         capture_output=True, text=True, timeout=timeout)
        except Exception as error:
            def partial_text(value):
                return value.decode("utf-8", errors="replace") if isinstance(value, bytes) else value or ""

            (OUTPUT / f"{prefix}-runner.txt").write_text(
                partial_text(getattr(error, "stdout", None)) + partial_text(getattr(error, "stderr", None)))
            self.note("fast-ui-snapshot-failed", label=label, started_monotonic=started,
                      finished_monotonic=time.monotonic(), runner=f"{prefix}-runner.txt",
                      error=f"{type(error).__name__}: {error}")
            raise
        finished = time.monotonic()
        (OUTPUT / f"{prefix}-runner.txt").write_text(result.stdout + result.stderr)
        record = {}
        for line in result.stdout.splitlines():
            if line.startswith("INSTRUMENTATION_RESULT: "):
                key, separator, value = line.removeprefix("INSTRUMENTATION_RESULT: ").partition("=")
                if separator:
                    if key in record:
                        raise RuntimeError(f"Duplicate snapshot result key: {key}")
                    record[key] = value
        if not re.search(r"(?m)^INSTRUMENTATION_CODE: -1\s*$", result.stdout):
            raise RuntimeError(f"API33 snapshot helper failed: {prefix}-runner.txt")
        self.note("fast-ui-snapshot", label=label,
                  xml=f"{prefix}.xml" if record["status"] == "snapshot" else None,
                  started_monotonic=started, finished_monotonic=finished,
                  guest_started_elapsed_ns=int(record["started_elapsed_ns"]),
                  guest_finished_elapsed_ns=int(record["finished_elapsed_ns"]),
                  guest_connection_started_elapsed_ns=int(record["connection_started_elapsed_ns"]),
                  guest_connection_finished_elapsed_ns=int(record["connection_finished_elapsed_ns"]),
                  guest_root_wait_ms=int(record["root_wait_ms"]),
                  guest_root_read_attempts=int(record["root_read_attempts"]),
                  guest_root_reads=json.loads(record["root_reads_json"]),
                  guest_root_unavailable_reason=record.get("root_unavailable_reason"),
                  guest_root_window_id=record.get("root_window_id"), status=record["status"])
        if record["status"] == "root-unavailable":
            return None
        if record["status"] != "snapshot":
            raise RuntimeError(f"Snapshot helper returned {record['status']}: {prefix}-runner.txt")
        xml = base64.b64decode(record["xml_base64"], validate=True).decode("utf-8")
        (OUTPUT / f"{prefix}.xml").write_text(xml)
        root = ET.fromstring(xml)
        frame = root.find("node")
        if frame is None or frame.get("package") != "com.privi.app":
            raise RuntimeError(f"Transient snapshot is not the Privi foreground window: {prefix}.xml")
        self.transient_snapshot = {
            "root": root, "xml": f"{prefix}.xml",
            "snapshot_started_monotonic": started, "snapshot_finished_monotonic": finished,
            "valid_until_monotonic": started + 3,
        }
        return root

    def immediate_png(self, label, tap_started, tap_finished, *, deadline=None):
        self.sequence += 1
        prefix = f"release-ui-{self.sequence:03d}-{label}"
        started = time.monotonic()
        timeout = min(15, deadline - started) if deadline is not None else 15
        if timeout <= 0:
            raise TimeoutError("Immediate control PNG deadline expired")
        try:
            path, _ = capture(prefix, timeout=timeout)
        except Exception as error:
            self.note("transient-tap-png-failed", tap_started_monotonic=tap_started,
                      tap_finished_monotonic=tap_finished, png_started_monotonic=started,
                      png_finished_monotonic=time.monotonic(), error=f"{type(error).__name__}: {error}")
            raise
        self.note("transient-tap-png", screenshot=path.name,
                  tap_started_monotonic=tap_started, tap_finished_monotonic=tap_finished,
                  png_started_monotonic=started, png_finished_monotonic=time.monotonic())

    def controls_presentation(self, tap_started, tap_finished):
        """Require the tapped controls in real pixels before their 3s auto-hide."""
        self.sequence += 1
        frames = capture_burst(f"release-ui-{self.sequence:03d}-controls-tap")
        drawn = [controls_drawn(image, self.last_video) for _, image, _, _ in frames]
        self.note("controls-presentation-burst", drawn=drawn,
                  guest_uptime_seconds=[[before, after] for _, _, before, after in frames])
        if True not in drawn:
            raise AssertionError("Tapped player controls never appeared on the display")
        path, _, before, after = frames[drawn.index(True)]
        return {"screenshot": path.name, "tap_started_monotonic": tap_started,
                "tap_finished_monotonic": tap_finished, "status": "pending-human-PNG-review",
                "first_drawn_frame": drawn.index(True) + 1,
                "seconds_from_first_frame": round(float(before) - float(frames[0][2]), 2),
                "png_sha256": hashlib.sha256(path.read_bytes()).hexdigest(),
                "guest_screencap_before_uptime_seconds": before,
                "guest_screencap_after_uptime_seconds": after,
                "guest_capture_interval_uptime_centiseconds": [
                    round(float(before) * 100), round(float(after) * 100) + 1]}

    def reveal_and_tap(self, label):
        """Reveal again only when a slow tree read expired before any input."""
        for attempt in range(3):
            root = self.controls(True, capture_reveal_png=False)
            try:
                return self.tap_snapshot(root, label)
            except StaleSnapshotError:
                if attempt == 2:
                    raise
                self.controls(False)

    def tap_snapshot(self, root, label):
        snapshot = self.transient_snapshot
        if snapshot is None or snapshot["root"] is not root:
            self.note("transient-snapshot-rejected", label=label, reason="untracked-snapshot", input_sent=False)
            raise RuntimeError("Transient snapshot has no timing evidence; no input sent")
        matches = self.matches(root, label)
        clickable = [node for node in matches if node.get("clickable") == "true"]
        bounds = {self.bounds(node) for node in clickable or matches}
        if len(bounds) != 1:
            raise RuntimeError(f"Transient UI label is missing or ambiguous: {label!r}: {bounds}")
        left, top, right, bottom = next(iter(bounds))
        if right <= left or bottom <= top:
            raise RuntimeError(f"Transient UI label has no actual clickable area: {label!r}")
        started = time.monotonic()
        timing = {key: value for key, value in snapshot.items() if key != "root"}
        if started >= snapshot["valid_until_monotonic"]:
            self.note("transient-snapshot-rejected", label=label, reason="expired", input_sent=False,
                      attempted_monotonic=started, **timing)
            raise StaleSnapshotError("Transient control snapshot exceeded its 3s freshness window; no input sent")
        adb("shell", "input", "tap", str((left + right) // 2), str((top + bottom) // 2))
        finished = time.monotonic()
        if label == "Play":
            self.picture_resumes()
        else:
            self.immediate_png("tap-" + re.sub(r"[^A-Za-z0-9_.-]+", "-", label), started, finished)
        self.note("snapshot-node-tap", label=label, bounds=[left, top, right, bottom],
                  tap_started_monotonic=started, tap_finished_monotonic=finished, **timing)

    def picture_resumes(self):
        """A working clock or sound after Play does not prove a moving picture."""
        self.sequence += 1
        frames = capture_burst(f"release-ui-{self.sequence:03d}-tap-Play", count=8)
        moved = seconds_until_picture_moves(frames, self.last_video)
        self.note("picture-after-play", seconds_until_moving=moved,
                  guest_uptime_seconds=[[before, after] for _, _, before, after in frames])
        if moved is None:
            raise AssertionError("The restored picture stayed frozen after Play")

    def ui(self, label):
        self.sequence += 1
        prefix = f"release-ui-{self.sequence:03d}-{label}"
        remote = "/sdcard/privi-release-smoke-ui.xml"
        try:
            shell_text("uiautomator", "dump", remote)
            source = shell_text("cat", remote)
            (OUTPUT / f"{prefix}.xml").write_text(source)
            root = ET.fromstring(source)
        finally:
            adb("shell", "rm", "-f", remote)
        windows = shell_text("dumpsys", "window")
        (OUTPUT / f"{prefix}-window.txt").write_text(windows)
        if "Application Not Responding:" in windows or "Application Error:" in windows:
            raise RuntimeError(f"Android error dialog during {label}: {focus_from(windows)}")
        self.ui_capture(prefix, windows)
        return root

    @staticmethod
    def secure_window(windows):
        blocks = [block for block in re.split(r"(?m)^  Window #", windows)[1:]
                  if "com.privi.app/" in block.splitlines()[0]]
        flags = [re.search(r"(?m)^\s+fl=([^\n]+)", block) for block in blocks]
        if not flags or any(match is None for match in flags):
            raise RuntimeError("Actual Privi window flags are unavailable")
        return any(re.search(r"\bSECURE\b", match.group(1)) for match in flags)

    def ui_capture(self, prefix, windows):
        if self.screenshots_required:
            capture(prefix)
            return
        # First-run FLAG_SECURE can make screencap return zero bytes. Preserve
        # its actual output, but use the actual accessibility tree for setup.
        # This exception ends permanently after the user disables protection.
        raw = OUTPUT / f"{prefix}-screencap.bin"
        with raw.open("wb") as target:
            result = adb("exec-out", "screencap", "-p", stdout=target, stderr=subprocess.PIPE)
        (OUTPUT / f"{prefix}-screencap-stderr.txt").write_bytes(result.stderr)
        try:
            with Image.open(raw) as image:
                image.load()
                if image.format != "PNG":
                    raise UnidentifiedImageError("screencap did not return PNG")
        except UnidentifiedImageError as error:
            if not self.secure_window(windows):
                raise
            evidence = {"status": "unavailable-while-flag-secure", "raw": raw.name,
                        "raw_bytes": raw.stat().st_size, "native_secure": True,
                        "error": f"{type(error).__name__}: {error}"}
            (OUTPUT / f"{prefix}-capture-unavailable.json").write_text(json.dumps(evidence, indent=2))
            self.note("protected-setup-capture-unavailable", **evidence)
            return
        raw.replace(OUTPUT / f"{prefix}.png")

    def require_screenshots(self):
        if self.secure_window(shell_text("dumpsys", "window")):
            raise AssertionError("Block screenshots UI is off but native FLAG_SECURE remains set")
        self.screenshots_required = True
        self.ui("screenshots-unblocked")
        self.note("strict-native-png-required")

    @staticmethod
    def bounds(node):
        values = re.fullmatch(r"\[(-?\d+),(-?\d+)\]\[(-?\d+),(-?\d+)\]", node.get("bounds", ""))
        if values is None:
            raise RuntimeError(f"UI node has no physical bounds: {node.attrib}")
        return tuple(int(value) for value in values.groups())

    @staticmethod
    def matches(root, label):
        return [node for node in root.iter("node")
                if node.get("enabled") != "false" and any(
                    value == label or label in value.splitlines()
                    for value in (node.get("text", ""), node.get("content-desc", "")))]

    def find(self, label, *, timeout=20, scroll=False, resource_id=None, gallery_permission=False):
        deadline = time.monotonic() + timeout
        swipes = 0
        while True:
            root = self.ui("find")
            if gallery_permission and self.allow_gallery_permission(root):
                self.unlock_if_needed()
                continue
            nodes = ([node for node in root.iter("node")
                      if node.get("resource-id") == resource_id and node.get("enabled") != "false"]
                     if resource_id else self.matches(root, label))
            if nodes:
                clickable = [node for node in nodes if node.get("clickable") == "true"]
                candidates = clickable or nodes
                by_bounds = {self.bounds(node): node for node in candidates}
                if len(by_bounds) != 1:
                    raise RuntimeError(f"Ambiguous UI label {label!r}: {list(by_bounds)}")
                return root, next(iter(by_bounds.values()))
            if time.monotonic() >= deadline:
                raise TimeoutError(f"Release UI did not expose {label!r}")
            if scroll and swipes < 6:
                frame = root.find("node")
                left, top, right, bottom = self.bounds(frame)
                x = str((left + right) // 2)
                adb("shell", "input", "swipe", x, str(round(top + (bottom - top) * .8)),
                    x, str(round(top + (bottom - top) * .4)), "350")
                swipes += 1
            time.sleep(.3)

    def tap(self, label, **kwargs):
        _, node = self.find(label, **kwargs)
        left, top, right, bottom = self.bounds(node)
        pressed_at = time.monotonic()
        adb("shell", "input", "tap", str((left + right) // 2), str((top + bottom) // 2))
        self.note("tap", label=label, bounds=[left, top, right, bottom])
        return pressed_at

    def allow_gallery_permission(self, root):
        identifier = "com.android.permissioncontroller:id/permission_allow_button"
        if not any(node.get("resource-id") == identifier for node in root.iter("node")):
            return False
        messages = [node.get("text", "") for node in root.iter("node")
                    if node.get("resource-id") == "com.android.permissioncontroller:id/permission_message"]
        if len(messages) != 1 or "photos and videos" not in messages[0].casefold():
            raise RuntimeError(f"Unexpected system permission prompt: {messages}")
        if self.gallery_permission_granted:
            raise RuntimeError("Photos/videos permission remained or reappeared after one actual Allow tap")
        self.tap("Allow gallery photos and videos", resource_id=identifier)
        self.gallery_permission_granted = True
        return True

    def switch(self, label, enabled, *, scroll=False):
        def control_for(root, node):
            parents = {child: parent for parent in root.iter() for child in parent}
            candidate = node
            while candidate is not None:
                controls = [item for item in candidate.iter("node") if item.get("checkable") == "true"]
                if len(controls) == 1:
                    return controls[0]
                candidate = parents.get(candidate)
            raise RuntimeError(f"UI switch state is unavailable for {label!r}")

        root, node = self.find(label, scroll=scroll)
        control = control_for(root, node)
        previous = control.get("checked") == "true"
        if previous != enabled:
            left, top, right, bottom = self.bounds(control)
            adb("shell", "input", "tap", str((left + right) // 2), str((top + bottom) // 2))
            root, node = self.find(label)
            if (control_for(root, node).get("checked") == "true") != enabled:
                raise AssertionError(f"Actual UI switch did not change {label!r} to {enabled}")
        self.note("switch", label=label, requested=enabled, previous=previous)

    def pattern(self, title):
        root, _ = self.find(title)
        frame_left, _, frame_right, _ = self.bounds(root.find("node"))
        width = frame_right - frame_left
        candidates = []
        for node in root.iter("node"):
            if node.get("package") != "com.privi.app" or node.get("scrollable") != "true":
                continue
            left, top, right, bottom = self.bounds(node)
            if .35 * width < right - left < .95 * width and .90 < (right - left) / max(1, bottom - top) < 1.10:
                candidates.append((left, top, right, bottom))
        if len(set(candidates)) != 1:
            raise RuntimeError(f"Pattern grid is not uniquely exposed in actual accessibility bounds: {candidates}")
        left, top, right, bottom = candidates[0]
        # The public 3x3 gesture widget places dots at 12%, 50%, 88% of
        # its actual accessible square. This is input geometry, not a video oracle.
        points = [(round(left + (right - left) * x), round(top + (bottom - top) * y))
                  for x, y in [(.12, .12), (.50, .12), (.50, .50), (.50, .88)]]
        commands = [f"input motionevent DOWN {points[0][0]} {points[0][1]}"]
        for start, end in zip(points, points[1:]):
            for step in range(1, 13):
                x = round(start[0] + (end[0] - start[0]) * step / 12)
                y = round(start[1] + (end[1] - start[1]) * step / 12)
                commands.append(f"input motionevent MOVE {x} {y}")
        commands.append(f"input motionevent UP {points[-1][0]} {points[-1][1]}")
        adb("shell", "; ".join(commands))
        self.note("real-pattern-input", title=title, grid_bounds=candidates[0])

    def unlock(self):
        self.pattern("Draw your pattern")
        # Credential hashing is asynchronous. Until the lock screen leaves, it
        # consumes input meant for the retained route.
        deadline = time.monotonic() + 15
        while self.matches(self.ui("unlocking"), "Draw your pattern"):
            if time.monotonic() >= deadline:
                raise TimeoutError("The correct pattern did not unlock Privi")
            time.sleep(.2)

    def unlock_if_needed(self):
        if self.matches(self.ui("possible-lock"), "Draw your pattern"):
            self.unlock()

    def sample(self, label, *, compare_to=None, hidden=False):
        identifier = f"release-action-{len(RESULTS) + 1}"
        request = {"id": identifier, "op": "capture", "name": label}
        if hidden:
            _, image = capture(label + "-raw")
            request.update({"expectNoVideo": True, "viewport": [0, 0, *image.size]})
        else:
            request["aspect"] = 180 / 320
        if compare_to:
            request["compareTo"] = compare_to
        window = action_window(request)
        try:
            result = {"ok": True, "request": request, **window, **inspect_capture(request)}
        except Exception as error:
            RESULTS[identifier] = {"ok": False, "request": request, "error": str(error)}
            persist()
            raise
        RESULTS[identifier] = result
        persist()
        if not hidden:
            self.last_video = result["video_bounds"]
        return identifier

    def first_video(self, started_at):
        # Only the first cold PlayerScreen entry has a readiness window. Never
        # connect UIAutomator here: accessibility can request Flutter frames.
        deadline = started_at + 30
        index = 0
        while time.monotonic() < deadline:
            index += 1
            name = f"release-cold-first-{index:03d}"
            windows = adb("shell", "dumpsys", "window", capture_output=True, text=True,
                          timeout=min(5, deadline - time.monotonic())).stdout
            (OUTPUT / f"{name}-window.txt").write_text(windows)
            focus = focus_from(windows)
            if "Application Not Responding:" in windows or "Application Error:" in windows:
                raise RuntimeError(f"Android error dialog during cold start: {focus}")
            if "com.privi.app/" not in focus:
                raise RuntimeError(f"Cold PlayerScreen lost foreground: {focus}")
            if time.monotonic() >= deadline:
                break
            path, image = capture(name, timeout=min(5, deadline - time.monotonic()))
            observed = time.monotonic()
            try:
                bounds = content_bounds(image, [0, 0, *image.size])
            except AssertionError as error:
                if not str(error).startswith(("No actual synthetic video pixels", "No actual testsrc video")):
                    raise
                self.note("cold-first-video-waiting", screenshot=path.name,
                          elapsed_seconds=observed - started_at, foreground=focus, reason=str(error))
                remaining = deadline - time.monotonic()
                if remaining > 0:
                    time.sleep(min(.5, remaining))
                continue
            request = {"id": "release-cold-first", "op": "capture", "name": name, "aspect": 180 / 320}
            # The first real testsrc image must satisfy the original geometry
            # immediately. An incorrect ratio is never a readiness retry.
            RESULTS[request["id"]] = {"ok": True, "request": request,
                                      "android_foreground_window": focus,
                                      **inspect_capture(request, captured=(path, image))}
            persist()
            self.last_video = bounds
            self.note("cold-first-video-ready", screenshot=path.name,
                      elapsed_seconds=observed - started_at, foreground=focus)
            return observed - started_at
        raise TimeoutError("No actual fixture video within 30s of the initial In order tap")

    def blank(self):
        if self.last_video is None:
            raise RuntimeError("Blank input requires actual fixture video bounds")
        left, top, right, bottom = self.last_video
        # Stay clear of the centred Previous/Play/Next buttons.
        return round(left + (right - left) * .2), round(top + (bottom - top) * .35)

    def controls(self, visible, *, capture_reveal_png=True, observation_label=None, observation_phase=None):
        deadline = time.monotonic() + 8
        shown_by_tap = None
        tap_png_captured = False
        root = self.fast_ui("controls-before", deadline=deadline)
        while root is None:
            if time.monotonic() >= deadline:
                raise TimeoutError("No actual accessibility root within the controls deadline")
            time.sleep(min(.1, max(0, deadline - time.monotonic())))
            root = self.fast_ui("controls-before", deadline=deadline)
        presentation = visible and capture_reveal_png
        if presentation and (not observation_label or observation_phase not in ("before-pip", "after-restore")):
            raise ValueError("Control presentation observation requires its planned label and phase")
        if presentation and self.matches(root, "Player settings"):
            self.note("controls-presentation-rejected", reason="initial-controls-visible", input_sent=False)
            raise AssertionError("Control presentation observation requires initially hidden controls")
        if bool(self.matches(root, "Player settings")) != visible:
            x, y = self.blank()
            started = time.monotonic()
            if started >= deadline:
                raise TimeoutError("Blank tap controls deadline expired before input")
            adb("shell", "input", "tap", str(x), str(y), timeout=deadline - started)
            finished = time.monotonic()
            if visible:
                shown_by_tap = started
            if presentation:
                # The ordinary tap must clear the 300ms double-tap arena and
                # 180ms fade before A samples pixels. Keep the original 8s cap.
                ready_at = finished + .5
                if ready_at >= deadline:
                    raise TimeoutError("No controls budget remains for the presentation observation")
                time.sleep(max(0, ready_at - time.monotonic()))
                evidence = self.controls_presentation(started, finished)
                evidence = {"label": observation_label, "phase": observation_phase, **evidence}
                self.controls_png_review.append(evidence)
                self.transient_snapshot = None
                self.note("controls-reveal-png-observation", **evidence,
                          presentation_not_before_monotonic=ready_at,
                          evidence="actual PNG requires human review; no later XML visibility claim")
                return None
            # Presentation observation and the next button click are separate
            # planned actions. The latter needs a fresh tree before the 3s hide,
            # with its PNG taken only after the complete ordinary button tap.
            if not visible or capture_reveal_png:
                self.immediate_png("controls-tap", started, finished, deadline=deadline)
                tap_png_captured = True
            else:
                self.note("controls-reveal-png-deferred", tap_started_monotonic=started,
                          tap_finished_monotonic=finished,
                          reason="next planned button tap uses this fresh accessibility snapshot")
            root = None
        while root is None or bool(self.matches(root, "Player settings")) != visible:
            if time.monotonic() >= deadline:
                raise AssertionError(f"Real blank tap did not make controls visible={visible}")
            root = self.fast_ui("controls-after", deadline=deadline)
            if root is None or bool(self.matches(root, "Player settings")) != visible:
                time.sleep(min(.2, max(0, deadline - time.monotonic())))
        if visible and shown_by_tap is not None:
            # A later tree can describe controls from before their automatic
            # hide. Do not turn a slow PNG/tree round trip into a stale tap.
            self.transient_snapshot["show_input_started_monotonic"] = shown_by_tap
            self.transient_snapshot["valid_until_monotonic"] = min(
                self.transient_snapshot["valid_until_monotonic"], shown_by_tap + 3)
        self.note("blank-tap-controls", visible=visible,
                  capture_reveal_png=capture_reveal_png, tap_png_captured=tap_png_captured,
                  show_input_started_monotonic=shown_by_tap,
                  evidence="accessibility only; actual PNG presentation requires review")
        return root

    def motion(self, label):
        first = self.sample(label + "-first")
        time.sleep(2.1)
        second = self.sample(label + "-second", compare_to=first)
        return first, second

    def badge_visible(self, path):
        with Image.open(path) as image:
            width, height = image.size
            # Read only the actual top-centre badge pixels. Host OCR does not
            # connect accessibility or request an application rendering frame.
            area = ImageOps.invert(image.crop((width // 4, 0, width * 3 // 4,
                                               height * 3 // 10)).convert("L"))
            area = area.resize((width, height * 6 // 10))
        crop = OUTPUT / (path.stem + "-badge.png")
        area.save(crop)
        result = subprocess.run(["tesseract", str(crop), "stdout", "--psm", "11"],
                                check=True, capture_output=True, text=True, timeout=10)
        (OUTPUT / (path.stem + "-badge-ocr.txt")).write_text(result.stdout)
        return bool(re.search(r"(?<![A-Za-z0-9])2\s*[xX×](?![A-Za-z0-9])", result.stdout))

    def badge(self, identifier, expected):
        path = OUTPUT / RESULTS[identifier]["screenshot"]
        visible = self.badge_visible(path)
        if visible != expected:
            raise AssertionError(f"Actual PNG 2x badge visible={visible}, expected={expected}: {path.name}")
        self.note("native-png-2x-badge", screenshot=path.name, visible=visible)

    def await_held_badge(self, label, pressed_at):
        # The long-press delay starts when Android delivers DOWN. Measure the
        # badge instead of assuming one fixed delay on a software renderer.
        started = time.monotonic()
        frames = capture_burst(f"{label}-2x-wait", count=8)
        for path, _, before, _ in frames:
            if self.badge_visible(path):
                self.note("held-badge-visible", label=label, screenshot=path.name,
                          seconds_after_down_command=round(
                              started - pressed_at + float(before) - float(frames[0][2]), 2))
                return
        raise AssertionError("Held 2x badge did not appear on the display")

    def hold(self, label):
        self.controls(False)
        x, y = self.blank()
        try:
            adb("shell", "input", "motionevent", "DOWN", str(x), str(y))
            self.await_held_badge(label, time.monotonic())
            held_frames = self.motion(label + "-2x")
        finally:
            adb("shell", "input", "motionevent", "UP", str(x), str(y))
        for frame in held_frames:
            self.badge(frame, True)
        time.sleep(.4)
        for frame in self.motion(label + "-released"):
            self.badge(frame, False)

    def power(self, awake):
        deadline = time.monotonic() + 12
        while True:
            power = shell_text("dumpsys", "power")
            if ("mWakefulness=Awake" if awake else "mWakefulness=Asleep") in power:
                self.note("physical-power-state", awake=awake)
                return
            if time.monotonic() >= deadline:
                raise TimeoutError(f"Physical power did not become awake={awake}")
            time.sleep(.2)

    def pip_return(self, label, screen_off):
        # Prepare A independently; A itself must observe hidden -> one blank tap.
        self.note("controls-presentation-preparation", label=label, target="hidden")
        self.controls(False)
        # A: preserve the independent blank-tap presentation observation. Its
        # actual PNG still requires review even if the later PiP click works.
        self.note("controls-presentation-observation", phase="start", label=label,
                  actual_png_review_required=True)
        self.controls(True, observation_label=label, observation_phase="before-pip")
        self.note("controls-presentation-observation", phase="recorded", label=label,
                  actual_png_review_required=True, status="pending-human-PNG-review")
        self.controls(False)
        # B: a new planned reveal/click, without a PNG/tree round trip between
        # showing the controls and sending the single ordinary button tap.
        self.reveal_and_tap("Picture in picture")
        deadline = time.monotonic() + 10
        while True:
            activities = shell_text("dumpsys", "activity", "activities")
            if re.search(r"(?:mode=pinned|windowingMode=2|mWindowingMode=2)", activities, re.I):
                (OUTPUT / f"{label}-pip-activities.txt").write_text(activities)
                break
            if time.monotonic() >= deadline:
                raise TimeoutError("Actual Activity did not enter pinned/PiP mode")
            time.sleep(.2)
        capture(label + "-pip")
        if screen_off:
            adb("shell", "input", "keyevent", "223")
            self.power(False)
            save_graphics_state(label + "-asleep")
            capture(label + "-asleep")
            adb("shell", "input", "keyevent", "224")
            self.power(True)
            adb("shell", "wm", "dismiss-keyguard")
        adb("shell", "am", "start", "-n", "com.privi.app/.MainActivity")
        self.find("Draw your pattern")
        save_graphics_state(label + "-locked-fullscreen")
        self.sample(label + "-locked-fullscreen", hidden=True)
        self.unlock()
        # The video is paused here. Its picture must return without Play.
        self.sample(label + "-paused-restored")
        self.reveal_and_tap("Play")
        self.controls(False)
        save_graphics_state(label + "-unlocked")
        self.motion(label + "-restored")
        self.controls(True, observation_label=label, observation_phase="after-restore")
        self.controls(False)


    def hold_first_item(self):
        """Select the first media tile; tiles are the only large long-press targets."""
        deadline = time.monotonic() + 20
        while True:
            root = self.ui("media-items")
            left, top, right, bottom = self.bounds(root.find("node"))
            screen = (right - left) * (bottom - top)
            tiles = [self.bounds(node) for node in root.iter("node")
                     if node.get("long-clickable") == "true" and node.get("package") == "com.privi.app"]
            tiles = sorted((t, l, r, b) for l, t, r, b in tiles if (r - l) * (b - t) > screen * .02)
            if tiles:
                break
            if time.monotonic() >= deadline:
                raise TimeoutError("The folder shows no media tile")
            time.sleep(.3)
        top, left, right, bottom = tiles[0]
        x, y = str((left + right) // 2), str((top + bottom) // 2)
        adb("shell", "input", "swipe", x, y, x, y, "1000")

    def export_trim(self, *, replace, listing, removes_original):
        """Cut to the current keyframe and export. Returns (before, after) file names."""
        before = listing()
        self.tap("Set start")
        self.tap("Export")
        self.find("Save as new")
        if replace:
            self.tap("Replace original")
        self.tap("Export")
        if removes_original:
            # Android itself asks before an app deletes a gallery file.
            self.tap("Allow gallery deletion", resource_id="android:id/button1", timeout=40)
            self.unlock_if_needed()
        deadline = time.monotonic() + 40
        while True:
            after = listing()
            if after - before and (not removes_original or before - after):
                break
            if time.monotonic() >= deadline:
                raise TimeoutError(f"Trim did not finish: before={sorted(before)}, after={sorted(after)}")
            time.sleep(.5)
        if len(after - before) != 1 or len(before - after) != int(removes_original):
            raise AssertionError(f"Unexpected files after trimming: {sorted(before)} -> {sorted(after)}")
        staged = shell_text("sh", "-c", "'ls /sdcard/.privateheart_vault/.trim 2>/dev/null || true'").split()
        if staged:
            raise AssertionError(f"Trimming left staged files: {staged}")
        self.note("trim-exported", replace=replace, before=sorted(before), after=sorted(after))
        return before, after

    def trim_in_gallery(self):
        """Save as new, then replace, on a real MediaStore folder."""
        folder = "/sdcard/Movies/PriviTrimSmoke"

        def listing():
            return set(shell_text("ls", folder).split())

        for replace in (False, True):
            self.hold_first_item()
            self.tap("Trim")
            self.find("Set start", timeout=40)
            self.tap("Next keyframe")
            time.sleep(1)
            before, after = self.export_trim(
                replace=replace, listing=listing, removes_original=replace)
            self.find("PriviTrimSmoke", timeout=30)
            name = next(iter(after - before))
            local = OUTPUT / f"release-trim-{'replace' if replace else 'new'}.mp4"
            adb("pull", f"{folder}/{name}", str(local), capture_output=True, timeout=30)
            probe = json.loads(subprocess.run(
                ["ffprobe", "-v", "error", "-show_streams", "-show_format", "-of", "json", str(local)],
                check=True, capture_output=True, text=True, timeout=15).stdout)
            kinds = sorted(stream["codec_type"] for stream in probe["streams"])
            seconds = float(probe["format"]["duration"])
            if kinds != ["audio", "video"] or not 25 < seconds < 51:
                raise AssertionError(f"Trimmed gallery file is wrong: {kinds}, {seconds}s")
            media = shell_text("content", "query", "--uri", "content://media/external/video/media",
                               "--projection", "_display_name:relative_path")
            registered = {match for match in re.findall(r"_display_name=([^,]+), relative_path=Movies/PriviTrimSmoke/", media)}
            if registered != after:
                raise AssertionError(f"Gallery lists {sorted(registered)}, folder has {sorted(after)}")
            self.note("trim-gallery-verified", name=name, seconds=seconds, streams=kinds)

    def trim_in_player(self):
        """Replace the playing vault video; playback must continue with the clip."""
        def listing():
            return set(shell_text("find", "/sdcard/.privateheart_vault", "-type", "f",
                                  "-name", "'*.mp4'").split())

        self.reveal_and_tap("Trim")
        self.find("Set start", timeout=40)
        # The original moves to the Recycle Bin, so its file stays.
        self.export_trim(replace=True, listing=listing, removes_original=False)
        time.sleep(3)
        self.controls(False)
        self.motion("release-trim-player")


def flutter_errors(log):
    """Errors the app did not handle. Release builds print the first framework
    error with its stack and shorten later ones, so a screen can look right."""
    return [line for line in log.splitlines()
            if re.search(r"\bflutter\s*(?:\(\s*\d+\))?:", line)
            and re.search(r"Unhandled Exception|Another exception was thrown|: #0\s", line)]


def release_smoke(artifact_directory):
    smoke = ReleaseSmoke()
    review_plan = [(f"release-{cycle}-{transition}", phase)
                   for cycle in range(1, 3) for transition in ("expand", "screen-off")
                   for phase in ("before-pip", "after-restore")]
    report = {"passed": False, "automated_steps_passed": False, "status": "running",
              "human_review_required": True,
              "controls_png_review_plan": [{"label": label, "phase": phase} for label, phase in review_plan],
              "controls_png_review": smoke.controls_png_review,
              "release_run_id": os.environ.get("RELEASE_RUN_ID"),
              "repository": os.environ.get("RELEASE_REPOSITORY")}
    try:
        apks = list(pathlib.Path(artifact_directory).rglob("*.apk"))
        if len(apks) != 1:
            raise RuntimeError(f"Expected exactly one release APK artifact, found {len(apks)}")
        apk = apks[0]
        digest = hashlib.sha256(apk.read_bytes()).hexdigest()
        expected = pathlib.Path(str(apk) + ".sha256").read_text().split()[0].lower()
        if digest != expected:
            raise AssertionError("Downloaded release APK does not match its supplied SHA-256")
        report.update({"apk": str(apk), "apk_sha256": digest})
        if shell_text("pm", "list", "packages", "com.privi.app"):
            raise RuntimeError("Release smoke requires a fresh emulator without an existing Privi installation")
        installed = adb("install", "--no-streaming", str(apk), capture_output=True, text=True, timeout=120)
        (OUTPUT / "release-apk-install.txt").write_text(installed.stdout + installed.stderr)
        package = shell_text("dumpsys", "package", "com.privi.app")
        (OUTPUT / "release-installed-package.txt").write_text(package)
        if re.search(r"(?:pkgFlags|flags)=\[[^\]]*\bDEBUGGABLE\b", package):
            raise AssertionError("Selected APK is debuggable rather than an actual release APK")
        smoke.prepare_fast_ui()
        # Extend the verified 3s source by stream copying, so real setup/PiP UI
        # cannot reach EOF while the smoke is still navigating. Geometry and
        # motion expectations remain those of the external 180x320 source.
        video = OUTPUT / "PriviReleaseSmoke.mp4"
        subprocess.run(["ffmpeg", "-hide_banner", "-loglevel", "error", "-y",
                        "-stream_loop", "-1", "-i", "integration_test/fixtures/portrait.mp4",
                        "-t", "600", "-map", "0:v:0", "-map", "0:a:0", "-c", "copy",
                        "-movflags", "+faststart", str(video)], check=True, timeout=45)
        probe = subprocess.run(["ffprobe", "-v", "error", "-show_streams", "-show_format",
                                "-of", "json", str(video)], check=True, capture_output=True,
                               text=True, timeout=15)
        (OUTPUT / "release-synthetic-video.ffprobe.json").write_text(probe.stdout)
        report["synthetic_video_sha256"] = hashlib.sha256(video.read_bytes()).hexdigest()
        remote = "/sdcard/Movies/PriviReleaseSmoke/PriviReleaseSmoke.mp4"
        adb("shell", "mkdir", "-p", "/sdcard/Movies/PriviReleaseSmoke")
        adb("push", str(video), remote, capture_output=True, timeout=60)
        adb("shell", "am", "broadcast", "-a", "android.intent.action.MEDIA_SCANNER_SCAN_FILE",
            "-d", "file://" + remote, capture_output=True)
        # A second folder stays in the gallery; its video has five keyframes.
        trim_remote = "/sdcard/Movies/PriviTrimSmoke/PriviTrimSmoke.mp4"
        adb("shell", "mkdir", "-p", "/sdcard/Movies/PriviTrimSmoke")
        adb("push", "integration_test/fixtures/portrait-long.mp4", trim_remote, capture_output=True, timeout=60)
        adb("shell", "am", "broadcast", "-a", "android.intent.action.MEDIA_SCANNER_SCAN_FILE",
            "-d", "file://" + trim_remote, capture_output=True)
        media_deadline = time.monotonic() + 15
        while True:
            media = shell_text("content", "query", "--uri", "content://media/external/video/media",
                               "--projection", "_id:_display_name:relative_path")
            (OUTPUT / "release-synthetic-mediastore.txt").write_text(media)
            if "PriviReleaseSmoke.mp4" in media and "PriviTrimSmoke.mp4" in media:
                break
            if time.monotonic() >= media_deadline:
                raise TimeoutError("Synthetic video was not actually registered in MediaStore")
            time.sleep(.3)
        adb("shell", "am", "start", "-W", "-n", "com.privi.app/.MainActivity")
        smoke.pattern("Draw a pattern")
        smoke.pattern("Confirm pattern")
        if smoke.matches(smoke.ui("after-pattern-setup"), "Not now"):
            smoke.tap("Not now")
        smoke.tap("More")
        smoke.tap("Settings")
        smoke.switch("Block screenshots", False)
        smoke.require_screenshots()
        smoke.switch("Prefer external player", False, scroll=True)
        adb("shell", "input", "keyevent", "4")
        smoke.tap("Visible")
        root = smoke.ui("media-filter")
        if smoke.allow_gallery_permission(root):
            smoke.unlock_if_needed()
            root = smoke.ui("media-filter-after-permission")
        if smoke.matches(root, "Photos only · tap for videos"):
            smoke.tap("Photos only · tap for videos")
        root = smoke.ui("gallery-permission")
        if smoke.matches(root, "Grant permission"):
            smoke.tap("Grant permission")
            prompt, _ = smoke.find(
                "Allow gallery photos and videos",
                resource_id="com.android.permissioncontroller:id/permission_allow_button")
            smoke.allow_gallery_permission(prompt)
            smoke.unlock_if_needed()
        _, folder = smoke.find("PriviReleaseSmoke", gallery_permission=True)
        left, top, right, bottom = smoke.bounds(folder)
        adb("shell", "input", "swipe", str((left + right) // 2), str((top + bottom) // 2),
            str((left + right) // 2), str((top + bottom) // 2), "1000")
        smoke.tap("Hide")
        root = smoke.ui("hide-access")
        if smoke.matches(root, "Open settings"):
            smoke.tap("Open settings")
            smoke.switch("Allow access to manage all files", True)
            adb("shell", "input", "keyevent", "4")
            smoke.unlock_if_needed()
            _, folder = smoke.find("PriviReleaseSmoke")
            left, top, right, bottom = smoke.bounds(folder)
            adb("shell", "input", "swipe", str((left + right) // 2), str((top + bottom) // 2),
                str((left + right) // 2), str((top + bottom) // 2), "1000")
            smoke.tap("Hide")
        smoke.find("Hide folder?")
        smoke.tap("Hide")
        smoke.tap("Invisible")
        smoke.tap("PriviReleaseSmoke", timeout=40)
        smoke.tap("Play playlist")
        started_at = smoke.tap("In order")
        report["cold_first_video_seconds"] = smoke.first_video(started_at)
        smoke.controls(False)
        smoke.sample("release-player-initial")
        for cycle in range(1, 3):
            smoke.hold(f"release-{cycle}-hold")
            smoke.pip_return(f"release-{cycle}-expand", False)
            smoke.pip_return(f"release-{cycle}-screen-off", True)
        smoke.trim_in_player()
        for _ in range(3):
            adb("shell", "input", "keyevent", "4")
            time.sleep(1)
            if smoke.matches(smoke.ui("leave-player"), "Visible"):
                break
        smoke.tap("Visible")
        smoke.tap("PriviTrimSmoke")
        smoke.trim_in_gallery()
        errors = flutter_errors(shell_text("logcat", "-d", "-v", "threadtime", "-s", "flutter"))
        if errors:
            raise AssertionError("The app reported errors:\n" + "\n".join(errors[:20]))
        required = ("label", "phase", "screenshot", "png_sha256", "tap_started_monotonic",
                    "tap_finished_monotonic", "guest_screencap_before_uptime_seconds",
                    "guest_screencap_after_uptime_seconds", "guest_capture_interval_uptime_centiseconds")
        identities, files = set(), set()
        for observation in smoke.controls_png_review:
            if any(observation.get(key) is None for key in required):
                raise RuntimeError("A control PNG review entry is missing required evidence")
            interval = observation["guest_capture_interval_uptime_centiseconds"]
            if (not isinstance(interval, list) or len(interval) != 2
                    or any(type(value) is not int for value in interval) or interval[0] >= interval[1]):
                raise RuntimeError("A control PNG review entry has no valid guest capture interval")
            tap_times = [observation[key] for key in ("tap_started_monotonic", "tap_finished_monotonic")]
            if (any(type(value) not in (int, float) for value in tap_times)
                    or not float("-inf") < tap_times[0] <= tap_times[1] < float("inf")):
                raise RuntimeError("A control PNG review entry has no valid tap interval")
            identity = (observation["label"], observation["phase"])
            path = OUTPUT / observation["screenshot"]
            if identity in identities or path.resolve() in files:
                raise RuntimeError("Duplicate A control PNG review label/phase or screenshot file")
            identities.add(identity)
            files.add(path.resolve())
            if hashlib.sha256(path.read_bytes()).hexdigest() != observation["png_sha256"]:
                raise RuntimeError("A control PNG review checksum no longer matches its screenshot")
        if identities != set(review_plan):
            raise RuntimeError("A control PNG review must contain all eight planned label/phase observations")
        report.update(passed=None, automated_steps_passed=True, status="pending-human-PNG-review")
        report["completed_cycles"] = 2
    except Exception as error:
        report.update(passed=False, automated_steps_passed=False, status="failed")
        report["error"] = f"{type(error).__name__}: {error}"
        save_device_state("release-smoke-failed")
        save_graphics_state("release-smoke-failed")
        try:
            smoke.ui("failure")
        except Exception as diagnostic_error:
            report["ui_diagnostic_error"] = str(diagnostic_error)
        raise
    finally:
        cleanup_error = None
        try:
            smoke.close_fast_ui()
        except Exception as error:
            report["helper_cleanup_error"] = f"{type(error).__name__}: {error}"
            cleanup_error = error
            report.update(passed=False, automated_steps_passed=False, status="failed")
        (OUTPUT / "release-smoke-result.json").write_text(json.dumps(report, indent=2))
        save_device_state("release-smoke-final")
        save_graphics_state("release-smoke-final")
        if cleanup_error:
            raise cleanup_error


def main():
    global RECOVERY, HELD_POINT
    # Android Emulator's 10.0.2.2 aliases the host loopback interface.
    server = ThreadingHTTPServer(("127.0.0.1", 8766), Handler)
    threading.Thread(target=server.serve_forever, daemon=True).start()
    log = subprocess.Popen(["adb", "-s", SERIAL, "logcat", "-v", "raw",
                            "flutter:I", "PriviPlaybackValidation:I", "*:S"],
                           stdout=subprocess.PIPE, text=True)
    # Keep old/boot logs for diagnosis, but never execute their test markers.
    # A device-written fence remains in the buffer even if logcat connects late.
    fence = f"PRIVI_TEST_SESSION_{uuid.uuid4().hex}"
    (OUTPUT / "device-action-session.json").write_text(json.dumps({"fence": fence}))
    armed = False
    signal.signal(signal.SIGTERM, stop)
    try:
        adb("shell", "log", "-p", "i", "-t", "PriviPlaybackValidation", fence)
        for line in log.stdout:
            marker = line.strip()
            if marker == fence:
                armed = True
                print(f"Live Android actions armed at {fence}", flush=True)
                continue
            if not armed:
                continue
            if marker.startswith("PRIVI_TEST_DEVICE "):
                dispatch_action(marker.removeprefix("PRIVI_TEST_DEVICE "))
            elif marker == "PRIVI_TEST_PIP_SCREEN_OFF_REVOKED":
                if RECOVERY:
                    RECOVERY.cancel()
                print("Screen-off revoked playback before wake", flush=True)
                wake_and_return()
            elif marker == "PRIVI_TEST_PIP_SCREEN_OFF":
                adb("shell", "input", "keyevent", "223")
                RECOVERY = threading.Timer(12, recover_after_failure)
                RECOVERY.start()
            elif marker == "PRIVI_TEST_PIP_EXPAND":
                adb("shell", "am", "start", "-n", "com.privi.app/.MainActivity")
    finally:
        if RECOVERY:
            RECOVERY.cancel()
        if HELD_POINT is not None:
            adb("shell", "input", "motionevent", "UP", *(str(v) for v in HELD_POINT))
        log.terminate()
        server.shutdown()


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--preflight", action="store_true")
    modes.add_argument("--release-smoke", metavar="ARTIFACT_DIRECTORY")
    arguments = parser.parse_args()
    if arguments.preflight:
        preflight()
    elif arguments.release_smoke:
        release_smoke(arguments.release_smoke)
    else:
        main()
