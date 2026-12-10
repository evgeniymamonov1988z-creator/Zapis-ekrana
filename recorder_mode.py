"""Build-time edition and FFmpeg recording command. No trial dates or activation files."""
import os

# Changed to False only by the full-edition build, before compilation.
DEMO_EDITION = True
WATERMARK_TEXT = 'Экранник — ДЕМО'


def _font_path():
    if os.name == 'nt':
        fonts = os.path.join(os.environ.get('WINDIR', r'C:\Windows'), 'Fonts')
        candidates = [os.path.join(fonts, name) for name in ('arial.ttf', 'segoeui.ttf')]
    else:
        candidates = ['/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf',
                      '/usr/share/fonts/truetype/liberation2/LiberationSans-Regular.ttf']
    for path in candidates:
        if os.path.isfile(path):
            return path
    raise RuntimeError('Watermark font not found; DEMO recording cannot start without a watermark')


def _filter_path(path):
    # A quoted FFmpeg filter value still needs the drive-letter colon escaped.
    return path.replace('\\', '/').replace(':', r'\:').replace("'", r"\'")


def watermark_filter(work_dir):
    """Draw a permanent 4 x 4 translucent pattern in every encoded frame."""
    os.makedirs(work_dir, exist_ok=True)
    # Relative ASCII filename avoids quoting user profile paths in the filter.
    with open(os.path.join(work_dir, 'ekrannik_watermark.txt'), 'w', encoding='utf-8') as f:
        f.write(WATERMARK_TEXT)
    font = _filter_path(_font_path())
    filters = []
    for row in range(4):
        for col in range(4):
            filters.append(
                f"drawtext=fontfile='{font}':textfile=ekrannik_watermark.txt:"
                "fontsize='min(w/46,h/24)':fontcolor=white@0.28:"
                "borderw=1:bordercolor=black@0.25:"
                f"x=w*{col + 0.5}/4-tw/2:y=h*{row + 0.5}/4-th/2")
    return ','.join(filters)


def capture_command(ffmpeg, output, work_dir, source=None):
    """Use gdigrab in production; accept a synthetic source for isolated tests."""
    cmd = [ffmpeg, '-y']
    cmd += source if source is not None else ['-f', 'gdigrab', '-framerate', '30', '-i', 'desktop']
    if DEMO_EDITION:
        cmd += ['-vf', watermark_filter(work_dir)]
    cmd += ['-c:v', 'libx264', '-preset', 'ultrafast', '-crf', '23',
            '-an', '-pix_fmt', 'yuv420p', output]
    return cmd


def verify_recording_output(ffmpeg, output_dir):
    """Exercise this compiled edition without opening the GUI or contacting the network."""
    import json
    import subprocess
    os.makedirs(output_dir, exist_ok=True)
    tests = []
    for color, expected in [('black', 0), ('white', 255)]:
        video = os.path.join(output_dir, color + '.mp4')
        cmd = capture_command(ffmpeg, video, output_dir,
            ['-f', 'lavfi', '-i', f'color=c={color}:s=640x360:r=10', '-t', '0.8'])
        p = subprocess.run(cmd, cwd=output_dir, capture_output=True)
        if p.returncode:
            raise RuntimeError(p.stderr.decode('utf-8', 'replace')[-2500:])
        p = subprocess.run([ffmpeg, '-v', 'error', '-i', video,
                            '-f', 'rawvideo', '-pix_fmt', 'gray', '-'], capture_output=True)
        if p.returncode or len(p.stdout) != 640 * 360 * 8:
            raise RuntimeError('Encoded frame count verification failed')
        for n in range(8):
            frame = p.stdout[n * 640 * 360:(n + 1) * 640 * 360]
            for row in range(4):
                for col in range(4):
                    peak = max(abs(frame[y * 640 + x] - expected)
                        for y in range(row * 90, (row + 1) * 90)
                        for x in range(col * 160, (col + 1) * 160))
                    if (DEMO_EDITION and peak <= 12) or (not DEMO_EDITION and peak > 4):
                        raise RuntimeError(f'Edition/frame watermark mismatch: {color}/{n}/{row}/{col}')
        tests.append({'background': color, 'frames': 8, 'cells_per_frame': 16})
    with open(os.path.join(output_dir, 'verification.json'), 'w', encoding='utf-8') as f:
        json.dump({'passed': True, 'demo_edition': DEMO_EDITION, 'tests': tests}, f)
