import numpy as np 
import matplotlib 
matplotlib.use("Agg")
import matplotlib.pyplot as plt
from scipy.integrate import solve_ivp

FN, ZETA = 800.0, 0.7
WN = 2 * np.pi * FN
HARMONICS = [(440, 1.0), (880, 0.5), (1320,0.25)] # example notes

def H(f):
    w = 2 * np.pi * f
    return 1 / (WN ** 2 - w ** 2 + 2j * ZETA * WN * w)

def force(t):
    return sum(a * np.cos(2 * np.pi * f * t) for f, a in HARMONICS)

# comparing numerical solution vs Fourier series steady state 
t = np.linspace(0, 0.03, 3000)
num = solve_ivp(lambda s, u: [u[1], force(s) - 2 * ZETA * WN*u[1] - WN ** 2*u[0]],
                (0, t[-1]), [0,0], t_eval = t, rtol = 1e-9, atol=1e-14).y[0]

steady = sum(np.real(a * H(f) * np.exp(2j * np.pi * f * t)) for f, a in HARMONICS)
late = t > 0.02

print("max relative difference after 20 ms:", np.abs(num - steady)[late].max() / np.abs(steady).max())
eig = np.linalg.eigvals([[0, 1], [-WN**2, -2 * ZETA * WN]])
print("eigenvalues (1/s):", eig)

fig, (a, b, c) = plt.subplots(3, 1, figsize=(7, 10))
a.plot(eig.real, eig.imag, "x", ms=10); a.axhline(0, color="gray", lw=0.5); a.axvline(0, color="gray", lw=0.5)
a.set_xlim(-1.5 * WN, 0.3 * WN); a.set_xlabel("Real (1/s)"); a.set_ylabel("Imaginary (rad/s)")
a.set_title("Eigenvalues of A")
b.plot(t * 1000, num, label="numerical"); b.plot(t * 1000, steady, "k--", label="Fourier series steady state")
b.set_xlabel("Time (ms)"); b.set_ylabel("Cone displacement (m)")
b.legend()
f = np.logspace(1.3, 4, 500); w = 2 * np.pi * f
c.semilogx(f, 20*np.log10(np.abs(H(f)) * WN**2), label="displacement")
c.semilogx(f, 20*np.log10(np.abs(H(f)) * w**2), label="acceleration")
c.axvspan(122, 5493, alpha=0.15, label="peak band")
c.set_ylim(-60, 10); c.set_xlabel("Frequency (Hz)"); c.set_ylabel("Gain (dB)"); c.legend()
plt.tight_layout(); plt.savefig("speaker.png", dpi=200)

