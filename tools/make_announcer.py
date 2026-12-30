"""The arena announcer: every line he can say, spoken by Kokoro-82M (Apache 2.0, see ASSETS.md) and put
through the loudspeakers of a rink. Needs numpy, scipy, onnxruntime and ffmpeg, and the model in .tools/voice/.

Run: python tools/make_announcer.py [folder [voice [words in the names of the lines]]]

Lines are written as sounds, so that the joke names are said right. The model's own letters:
A as in day, I as in my, O as in go, W as in now, Y as in boy, and the stress mark goes before the vowel.
"""
import json, os, subprocess, sys
import numpy as np
from scipy.signal import butter, sosfilt, fftconvolve, resample_poly

HERE = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
VOICE = os.path.join(HERE, ".tools", "voice")
RATE = 24000

TEAMS = {
    "avalunch": "kˌɑləɹˈOdiO ˈævəlˌʌnʧ", "backhoes": "ʃəkˈɑɡˌus bˈækhˌOz", "boilers": "dˌɛdmˈʌntən bˈYləɹz",
    "boos": "sˌAnt lˈWzi bˈuz", "bottlecaps": "wˈɑʃɪŋtˌʌb bˈɑTᵊlkˌæps", "breadators": "næʃvˈɪl bɹˈɛdəTəɹz",
    "brewins": "bˈɔstən bɹˈuɪnz", "candycanes": "kˌɛɹəwˈInəɹ kˈændi kˌAnz", "canoedians": "mOnɹiˈɔl kənˈudiənz",
    "cinnators": "ˌɑTəwˈɑfᵊl sˈɪnəTəɹz", "coconuts": "vænkˈWʧ kˈOkənˌʌts", "evileggs": "nˌu ʤˈɜɹki ˈivᵊl ˈɛɡz",
    "eyelanders": "nˌu jˈʌk ˈIləndəɹz", "flans": "kˈWɡˌɛɹi flˈɑnz", "fryers": "fˌɪlidˈɛlfiə fɹˈIəɹz",
    "hotwings": "dətˈut hˈɑt wˌɪŋz", "jetlags": "wˈɪnipˌɛɡ ʤˈɛt lˌæɡz", "jorts": "klˈʌmzibˌʌs blˈu ʤˈɔɹts",
    "knits": "lˈɔst wˈAʤəz ɡˈOldən nˈɪts", "krackers": "siˈædᵊl kɹˈækəɹz", "leaks": "təɹˈɑntO mˈApᵊl lˈiks",
    "lightbulbs": "tˈæmpəɹ bˈA lˈItbˌʌlbz", "manmoths": "jˈutɑː mˈæn mˌɔθs", "mild": "mˌɪnəsnˈOTə mˈIld",
    "pancakes": "flˈɔɹɪdə pˈænkˌAks", "pigeons": "pˈɪtsbˌɜɹɡəɹ pˈɪʤənz", "quacks": "ˈænəhˌIp kwˈæks",
    "rings": "lˈWd ˈænʤələs ɹˈɪŋz", "savers": "bˌʌfəlˈOf sˈAvəɹz", "shakes": "sˌæn nˈOz ʃˈAks",
    "stares": "dˈʌləst stˈɛɹz", "strangers": "nˌu jˈOk stɹˈAnʤəɹz",
    "nation_canada": "kənˈʌkiə ˈA tˌim", "nation_czechia": "ʧˈɛk ɹəpˈʌblɪk bˈWnsi ʧˈɛks",
    "nation_finland": "fˈɪnɪʃlˌænd sˈWnə bˌYz", "nation_germany": "ʤˈɜɹmˌæni bɹˈætwˌɜɹsts",
    "nation_russia": "ɹˈʌʃɪn bˈɛɹ hˌʌɡz", "nation_sweden": "swˈitən mˈitbˌɔlz",
    "nation_switzerland": "swˈɪsəɹlənd hˈOli ʧˈizəz", "nation_usa": "junˈITəd skˈAts ʧˈizbˌɜɹɡəɹz",
}
ONES = ["", "wˈʌn", "tˈu", "θɹˈi", "fˈɔɹ", "fˈIv", "sˈɪks", "sˈɛvən", "ˈAt", "nˈIn", "tˈɛn", "əlˈɛvən", "twˈɛlv",
    "θɜɹtˈin", "fɔɹtˈin", "fɪftˈin", "sɪkstˈin", "sˌɛvəntˈin", "Atˈin", "nIntˈin"]
TENS = ["", "", "twˈɛnti", "θˈɜɹTi", "fˈɔɹTi", "fˈɪfti", "sˈɪksti", "sˈɛvənti", "ˈATi", "nˈInti"]
KINDS = {
    "tripping": "tɹˈɪpɪŋ", "hooking": "hˈʊkɪŋ", "high_stick": "hˈI stˈɪkɪŋ", "interference": "ˌɪntəɹfˈɪɹəns",
    "boarding": "bˈɔɹdɪŋ", "charging": "ʧˈɑɹʤɪŋ", "cross_checking": "kɹˈɔs ʧˈɛkɪŋ", "slashing": "slˈæʃɪŋ",
    "delay_of_game": "dəlˈA ʌv ɡˈAm", "roughing": "ɹˈʌfɪŋ",
}
SAYINGS = {
    "goal": "ɡˈOl!", "scored_by": "skˈɔɹd bI nˈʌmbəɹ,", "helped_by": "wɪð ðə əsˈɪst, nˈʌmbəɹ,", "and": "ænd nˈʌmbəɹ,",
    "penalty": "pˈɛnəlti! nˈʌmbəɹ,", "penalty_shot": "pˈɛnəlti ʃˈɑt!",
    "star_2": "jʊɹ θˈɜɹd stˈɑɹ, nˈʌmbəɹ,", "star_1": "jʊɹ sˈɛkənd stˈɑɹ, nˈʌmbəɹ,",
    "star_0": "ænd jʊɹ fˈɜɹst stˈɑɹ ʌv ðə ɡˈAm! nˈʌmbəɹ,",
    "star_2_goalie": "jʊɹ θˈɜɹd stˈɑɹ, ðə ɡˈOli fɔɹ ðə,", "star_1_goalie": "jʊɹ sˈɛkənd stˈɑɹ, ðə ɡˈOli fɔɹ ðə,",
    "star_0_goalie": "ænd jʊɹ fˈɜɹst stˈɑɹ ʌv ðə ɡˈAm! ðə ɡˈOli fɔɹ ðə,",
    "ambulance_1": "ɪz ðɛɹ ə dˈɑktəɹ ɪn ðə hˈWs? nˈɛvəɹ mˈInd. wi hæv ə tɹˈʌk.",
    "ambulance_2": "ðə ˈæmbjələns ɪz ˌɑn ði ˈIs. plˈiz mˈuv jʊɹ zæmbˈOni.",
    "run_over_1": "wˈʌps! hi mˈɪst ə spˈɑt. bˈækɪŋ ˈʌp.",
    "run_over_2": "ðə dɹˈIvəɹ wˈʊd lˈIk tu əpˈɑləʤˌIz. twˈIs.",
    "fire_truck_1": "lˈAdiz ænd ʤˈɛntəlmən, ðæt mˈæn ɪz ˌɑn fˈIəɹ. nˈO, ɹˈiəli.",
    "fire_truck_2": "sˈʌmbədi kˈul ðæt mˈæn dˈWn!",
    "hats_1": "hˈæt tɹˈɪk! nˈO ɹˈifˌʌndz ˌɑn hˈæts.",
    "hats_2": "ðæts ə hˈæt tɹˈɪk! ðə lˈɔst ænd fˈWnd ɪz nˈW fˈʊl.",
    "hot_dogs_1": "plˈiz stˈɑp θɹˈOɪŋ ðə hˈɑt dˌɔɡz.",
    "hot_dogs_2": "ɪts dˈɑləɹ hˈɑt dˌɔɡ nˈIt. wi ɹəɡɹˈɛt ðɪs.",
    "trash_1": "plˈiz du nˈɑt θɹˈO ɡˈɑɹbɪʤ æt ðə ɹˌɛfəɹˈi. ˈivən ðɪs wˌʌn.",
    "trash_2": "ðə ɹˌɛfəɹˈi θˈæŋks ju fɔɹ ðə snˈæks.",
    "ref_beating_1": "wi du nˈɑt kəndˈOn ðˈɪs. bˈʌt wi ʌndəɹstˈænd.",
    "ref_beating_2": "ɪz ðɛɹ ə ɹˌɛfəɹˈi ɪn ðə hˈWs? wi nˈid ənˈʌðəɹ wˌʌn.",
    "zamboni_1": "ɹˈɔŋ tˈIm, ʤˈɛɹi! ɡɛt ˈɔf ði ˈIs!",
    "zamboni_2": "ðə ˈIs məʃˈin ɪz ˈɜɹli. sˈO ɪz hɪz ɹɪtˈIəɹmənt.",
    "fan_1": "sˈɜɹ. sˈɜɹ! ðæt ɪz nˈɑt jʊɹ sˈit.",
    "fan_2": "ðɛɹ ɪz ə fˈæn ˌɑn ði ˈIs. plˈAəɹz, ju nˈO wˌʌt tu dˈu.",
    "fan_down_1": "ænd ðæts wˌI wi stˈA ɪn ˌWəɹ sˈits.",
    "fan_down_2": "hiz ˈWt! hi wɪl bi bˈɪld fɔɹ ðæt.",
    "shirt_cannon_1": "hˌu wˈɑnts ə tˈi ʃˌɜɹt?",
    "shirt_cannon_2": "hˈɛdz ˈʌp! fɹˈi ʃˈɜɹts!",
    "mascots_1": "nˈɑt ɪn fɹˈʌnt ʌv ðə kˈɪdz!",
    "mascots_2": "æt sˈɛntəɹ ˈIs, ðə mˈæskˌɑts hæv ʌnfˈɪnɪʃt bˈɪznəs.",
    "stands_1": "ðə ɹˈiəl fˈIt ɪz ɪn sˈɛkʃən wˈʌn twˈɛlv.",
    "stands_2": "plˈiz kˈip ˈɔl fˈIts ˌɑn ði ˈIs. θˈæŋk ju.",
}


def number(n):
    return ONES[n] if n < 20 else TENS[n // 10] + (" " + ONES[n % 10] if n % 10 else "")


def lines():
    """Every line, by the name of its file."""
    out = {"team_" + t: s + "," for t, s in TEAMS.items()}
    out.update({"n_%d" % n: number(n) + "." for n in range(1, 100)})
    out.update({"for_" + k: "tˈu mˈɪnəts, fɔɹ " + s + "." for k, s in KINDS.items()})
    out.update({"major_" + k: "fˈIv mˈɪnəts, fɔɹ " + s + "!" for k, s in KINDS.items()})
    out.update({"line_" + k: s for k, s in SAYINGS.items()})
    return out


class Speaker:
    def __init__(self, voice):
        import onnxruntime as ort
        options = ort.SessionOptions()
        options.intra_op_num_threads = 4
        self.net = ort.InferenceSession(os.path.join(VOICE, "model.onnx"), options)
        self.vocab = json.load(open(os.path.join(VOICE, "tokenizer.json"), encoding="utf8"))["model"]["vocab"]
        self.style = np.fromfile(os.path.join(VOICE, voice + ".bin"), np.float32).reshape(-1, 1, 256)

    def say(self, text, speed):
        text = text.replace("ː", "")
        strange = [c for c in text if c not in self.vocab]
        assert not strange, (text, strange)
        ids = [self.vocab[c] for c in text]
        x = self.net.run(None, {"input_ids": np.array([[0, *ids, 0]], np.int64), "style": self.style[len(ids)],
            "speed": np.array([speed], np.float32)})[0].ravel().astype(np.float64)
        assert not np.isnan(x).any(), text
        loud = np.flatnonzero(np.abs(x) > 0.012 * np.abs(x).max() + 1e-6)
        x = x[max(0, loud[0] - 240): loud[-1] + 900]
        x[-600:] *= np.linspace(1, 0, 600)
        return x


def hall(x):
    """Horns under the roof: no bass, no air, a bit too loud for them, and the far end answers."""
    x = sosfilt(butter(3, [260, 4800], "band", fs=RATE, output="sos"), x)
    x = np.tanh(2.2 * x / (np.sqrt(np.mean(x ** 2)) * 5.0))
    rng = np.random.default_rng(7)
    t = np.arange(int(0.9 * RATE)) / RATE
    tail = rng.normal(size=len(t)) * np.exp(-t * 7.0)
    tail = sosfilt(butter(2, [300, 2600], "band", fs=RATE, output="sos"), tail)
    tail *= 0.36 / np.sqrt(np.sum(tail ** 2))
    tail[0] += 1.0
    for late, much in ((0.085, 0.26), (0.170, 0.13)):
        tail[int(late * RATE)] += much
    return fftconvolve(x, tail)


def write(path, x):
    import wave
    x = resample_poly(x, 2, 3)  # 16000 a second holds all a loudspeaker lets through.
    with wave.open(path, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(16000)
        w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())


def main():
    folder = sys.argv[1] if len(sys.argv) > 1 else os.path.join(HERE, "assets", "audio", "pa")
    man = Speaker(sys.argv[2] if len(sys.argv) > 2 else "am_michael")
    only = sys.argv[3:]
    dry = os.path.join(VOICE, "dry")
    os.makedirs(folder, exist_ok=True)
    os.makedirs(dry, exist_ok=True)
    total = 0.0
    for name, text in lines().items():
        if only and not any(o in name for o in only):
            continue
        x = man.say(text, 0.92)
        write(os.path.join(dry, name + ".wav"), 0.8 * x / np.abs(x).max())
        y = hall(x)
        # Equally loud, whatever is said.
        y *= 0.16 / np.sqrt(np.mean(y[: len(x)] ** 2))
        y *= min(1.0, 0.94 / np.abs(y).max())
        wav = os.path.join(VOICE, name + ".wav")
        write(wav, y)
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-i", wav, "-map_metadata", "-1", "-fflags", "+bitexact", "-c:a", "libvorbis", "-q:a", "3",
            os.path.join(folder, name + ".ogg")], check=True)
        os.remove(wav)
        total += len(y) / RATE
        if only:
            print(name, "%.2f s" % (len(x) / RATE))
    print("%.0f seconds in all" % total)


main()
