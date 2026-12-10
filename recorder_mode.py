"""Build-time edition and FFmpeg recording command. No trial dates or activation files."""
import os

# Changed to False only by the full-edition build, before compilation.
DEMO_EDITION = True
WATERMARK_TEXTS = {'ru': 'Экранник — ДЕМО', 'en': 'Ekrannik — DEMO'}


def watermark_text(language='ru'):
    return WATERMARK_TEXTS['en' if str(language).lower().startswith('en') else 'ru']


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


def watermark_filter(work_dir, language='ru'):
    """Draw a permanent 4 x 4 translucent pattern in every encoded frame."""
    os.makedirs(work_dir, exist_ok=True)
    # Relative ASCII filename avoids quoting user profile paths in the filter.
    with open(os.path.join(work_dir, 'ekrannik_watermark.txt'), 'w', encoding='utf-8') as f:
        f.write(watermark_text(language))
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


def capture_command(ffmpeg, output, work_dir, source=None, language='ru'):
    """Use gdigrab in production; accept a synthetic source for isolated tests."""
    cmd = [ffmpeg, '-y']
    cmd += source if source is not None else ['-f', 'gdigrab', '-framerate', '30', '-i', 'desktop']
    if DEMO_EDITION:
        cmd += ['-vf', watermark_filter(work_dir, language)]
    cmd += ['-c:v', 'libx264', '-preset', 'ultrafast', '-crf', '23',
            '-an', '-pix_fmt', 'yuv420p', output]
    return cmd


def verify_recording_output(ffmpeg, output_dir):
    """Test both UI languages in this compiled edition without GUI or network."""
    import json
    import subprocess
    os.makedirs(output_dir, exist_ok=True)
    tests = []
    for language in ('ru', 'en'):
        for color, expected in [('black', 0), ('white', 255)]:
            work_dir = os.path.join(output_dir, language + '-' + color)
            os.makedirs(work_dir, exist_ok=True)
            video = os.path.join(work_dir, 'recording.mp4')
            cmd = capture_command(ffmpeg, video, work_dir,
                ['-f', 'lavfi', '-i', f'color=c={color}:s=640x360:r=10', '-t', '0.8'],
                language=language)
            actual_text = None
            if DEMO_EDITION:
                with open(os.path.join(work_dir, 'ekrannik_watermark.txt'), encoding='utf-8') as f:
                    actual_text = f.read()
                if actual_text != WATERMARK_TEXTS[language]:
                    raise RuntimeError('Watermark language mismatch: ' + language)
            elif '-vf' in cmd:
                raise RuntimeError('Full edition must not apply a watermark filter')
            p = subprocess.run(cmd, cwd=work_dir, capture_output=True)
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
                            raise RuntimeError(f'Edition/frame watermark mismatch: {language}/{color}/{n}/{row}/{col}')
            tests.append({'language': language, 'watermark_text': actual_text,
                          'background': color, 'frames': 8, 'cells_per_frame': 16})
    with open(os.path.join(output_dir, 'verification.json'), 'w', encoding='utf-8') as f:
        json.dump({'passed': True, 'demo_edition': DEMO_EDITION, 'tests': tests}, f, ensure_ascii=False)
