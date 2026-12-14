import numpy as np
import matplotlib
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from model import FS, N, HANN, fft, frame_peaks

tone = np.cos(2 * np.pi * 100.5 * np.arange(N)/N)
plt.figure(figsize=(8,4))
for name, win in [("Rectangular", np.ones(N)), ("Hann", HANN)]:
    mag = np.abs(np.fft.rfft(tone * win))
    db = 20 * np.log10(mag/mag.max() + 1e-12)
    plt.plot(np.arange(len(db)), db, ".-", label=name)
plt.xlim(70,130)
plt.ylim(-100,5)
plt.xlabel("Frequency bin")
plt.ylabel("Magnitude (dB re peak)")
plt.title("Leakage for a tone at bin 100.5")
plt.legend()
plt.tight_layout()
plt.savefig("leakage.png", dpi = 200)

# Resolution tradeoff 
for size in [512, 1024, 2048]:
    print(f" = {size:4d}: {FS / size:5.1f} Hz per bin, {1000 * size / FS:6.1f} ms per frame")