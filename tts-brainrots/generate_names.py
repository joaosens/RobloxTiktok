from pathlib import Path
import numpy as np
import soundfile as sf
from kokoro import KPipeline

OUTPUT_DIR = Path("C:/Sens/Projects/RobloxTiktok/assets/sounds/names")
SAMPLE_RATE = 24000
VOICE = "am_adam"
LANG_CODE = "a"  # Inglês Americano

NAMES: list[tuple[str, str]] = [
    ("cappucino_assassino", "Cappucino Assassino"),
    ("chimpanzini_bananini", "Chimpanzini Bananini"),
    ("tralalero_tralala", "Tralalero Tralala"),
    ("bailerina_cappucina", "Bailerina Cappucina"),
    ("gigachad_dourado", "Gigachad Dourado"),
    ("skibidi_toilet", "Skibidi Toilet"),
    ("meme_67", "Meme 67"),
    ("lirili_larila", "Lirili Larila"),
    ("bombardiro_crocodilo", "Bombardiro Crocodilo"),
    ("tung_tung_sahur", "Tung Tung Sahur"),
]


def to_numpy_audio(audio: object) -> np.ndarray:
    if hasattr(audio, "detach"):
        return audio.detach().cpu().numpy().astype(np.float32)
    return np.asarray(audio, dtype=np.float32)


def main() -> None:
    OUTPUT_DIR.mkdir(parents=True, exist_ok=True)
    pipeline = KPipeline(lang_code=LANG_CODE, repo_id="hexgrad/Kokoro-82M")

    for slug, text in NAMES:
        generator = pipeline(text, voice=VOICE)
        audio_chunks = [to_numpy_audio(audio) for _, _, audio in generator if audio is not None]

        if not audio_chunks:
            raise RuntimeError(f"Nenhum áudio foi gerado para: {text}")

        final_audio = np.concatenate(audio_chunks)
        out_path = OUTPUT_DIR / f"{slug}.wav"
        sf.write(str(out_path), final_audio, SAMPLE_RATE)
        duration = len(final_audio) / SAMPLE_RATE
        print(f"OK: {out_path.name} ({duration:.2f}s)")

    print(f"\nConcluído: {len(NAMES)} áudios gerados em {OUTPUT_DIR}")


if __name__ == "__main__":
    main()
