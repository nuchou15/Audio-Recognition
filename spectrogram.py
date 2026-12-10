# Generate a spectogram for analysis

import sys
import numpy as np
import matplotlib.pyplot as plt
from model import *

samples = load_samples(sys.argv[1]) # loading audio samples

# For every frame in the audio samples, perform FFT and store the resulting power spectrum
spectra = []
for f in frames(samples):
    # perform on windowed audio frames & only take first half of FFT results (b/c FFT is symmetrical)
    spectrum = np.abs(fft(f * HANN)[:N // 2]) ** 2 
    spectra.append(spectrum)
spectra = np.array(spectra).T # transpose- columns should represent frames and rows should represent freq. bins

# find frequency peaks. use zip to separate the coordinates into time and freq., so it's easier to plot. 
t, k = zip(*find_peaks(samples))

# Plotting the spectrogram
plt.imshow(10 * np.log10(spectra + 1e-12), origin="lower", aspect="auto")
plt.scatter(t, k, s=5, c="red")
plt.xlabel("Frame")
plt.ylabel("Frequency bin")
plt.show()