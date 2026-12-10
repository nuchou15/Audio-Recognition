from pydub import AudioSegment
import model

path = "songs/Drake - Hotline Bling.mp3"
a = AudioSegment.from_file(path)
print("file length:", len(a) / 1000, "s")
s = model.load_samples(path)
print("samples:", len(s), "=", len(s) / model.FS, "s at FS")