frame_pulse_w1..w8: cut out of the owner's video 6058.mp4. Run in one working folder (needs opencv, numpy, pillow, ncnn and the
models of the PyPI wheel realesrgan-ncnn-py in m/): ex.py (project files, vip-frames/source/video-se: F.npy, T.npy) -> cut.py (averages the repeats)
-> sharp.py 0..3 (four at once, about 27 minutes, realesrgan-x4plus) -> compose.py (transparency) -> fine.py 8 .. 15 (plate.py takes the number
off; second sharpening with realesr-animevideov3, lines under the light, colour, clean edge) -> toapp.py assets.
