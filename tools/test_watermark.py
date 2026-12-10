"""Check encoded frames for watermark coverage, all frames, concatenation and audio mux."""
import importlib.util
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT))
import recorder_mode


def run(cmd, cwd):
    p = subprocess.run(cmd, cwd=cwd, capture_output=True)
    if p.returncode:
        raise RuntimeError(p.stderr.decode('utf-8', 'replace')[-3000:])
    return p.stdout


def verify(ffmpeg, work, demo):
    recorder_mode.DEMO_EDITION = demo
    results = []
    for width, height in [(640, 360), (1280, 720)]:
        for color, expected in [('black', 0), ('white', 255)]:
            dst = work / f'{demo}-{width}-{color}.mp4'
            cmd = recorder_mode.capture_command(ffmpeg, str(dst), str(work),
                source=['-f', 'lavfi', '-i', f'color=c={color}:s={width}x{height}:r=10', '-t', '0.8'])
            run(cmd, work)
            frames = run([ffmpeg, '-v', 'error', '-i', str(dst), '-f', 'rawvideo', '-pix_fmt', 'gray', '-'], work)
            size = width * height
            assert len(frames) % size == 0 and len(frames) // size == 8
            for n in range(8):
                frame = frames[n * size:(n + 1) * size]
                for row in range(4):
                    for col in range(4):
                        peak = max(abs(frame[y * width + x] - expected)
                                   for y in range(row * height // 4, (row + 1) * height // 4)
                                   for x in range(col * width // 4, (col + 1) * width // 4))
                        assert peak > 12 if demo else peak <= 4, (demo, color, n, row, col, peak)
            results.append({'demo': demo, 'size': [width, height], 'background': color,
                            'frames': 8, 'all_16_cells_checked': True})
    return results


def main():
    ffmpeg = sys.argv[1] if len(sys.argv) > 1 else shutil.which('ffmpeg')
    with tempfile.TemporaryDirectory(prefix='watermark-check-') as tmp:
        work = Path(tmp)
        # Simulate obsolete state: neither file content nor system dates define the edition.
        for name in ['demo.flag', 'full.flag', 'license_AE.dat', '.demo_date_AE']:
            (work / name).write_text('obsolete-state-ignored')
        results = verify(ffmpeg, work, True) + verify(ffmpeg, work, False)
        # All segments already contain the pattern. Copy concat and audio mux cannot remove it.
        src = work / 'True-640-black.mp4'
        listing = work / 'segments.txt'
        listing.write_text("file '" + str(src).replace('\\', '/') + "'\n" +
                           "file '" + str(src).replace('\\', '/') + "'\n")
        joined = work / 'joined.mp4'
        run([ffmpeg, '-y', '-f', 'concat', '-safe', '0', '-i', str(listing), '-c', 'copy', str(joined)], work)
        muxed = work / 'muxed.mp4'
        run([ffmpeg, '-y', '-i', str(joined), '-f', 'lavfi', '-i', 'sine=frequency=440:duration=1.6',
             '-c:v', 'copy', '-c:a', 'aac', '-shortest', str(muxed)], work)
        before = run([ffmpeg, '-v', 'error', '-i', str(joined), '-f', 'rawvideo', '-pix_fmt', 'gray', '-'], work)
        after = run([ffmpeg, '-v', 'error', '-i', str(muxed), '-f', 'rawvideo', '-pix_fmt', 'gray', '-'], work)
        assert before == after
        results.append({'concat_and_audio_mux_preserve_all_frames': True})
        report = {'passed': True, 'tests': results}
        print(json.dumps(report, ensure_ascii=False, indent=2))


if __name__ == '__main__':
    main()
