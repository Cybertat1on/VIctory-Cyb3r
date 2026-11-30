"""Build the English and Russian benchmark graphics from benchmark-data.json.

Install Matplotlib, then run python docs/render-benchmarks.py.
"""

import json
from datetime import date
from pathlib import Path

import matplotlib

matplotlib.use("Agg")

from matplotlib import pyplot as plt
from matplotlib.patches import FancyBboxPatch
from matplotlib.ticker import FixedLocator


DOCS = Path(__file__).resolve().parent
BACKGROUND = "#06151D"
PANEL = "#0D2330"
CARD = "#102B38"
BORDER = "#24424E"
GRID = "#284451"
TEXT = "#EAF8FA"
MUTED = "#A9C3CA"
CYAN = "#79F0E0"
CORAL = "#FFA386"
INK = "#05282C"

LANGUAGES = {
    "en": {
        "months": "JAN FEB MAR APR MAY JUN JUL AUG SEP OCT NOV DEC".split(),
        "stage": "EXPERIMENTAL",
        "heading": "Full HD performance",
        "pipeline": "internal",
        "generation": "Frame generation off",
        "cap": "FPS cap",
        "road_check": "Road check · Feng Shui",
        "milestone": "Stability milestone · pending",
        "target": "Long-term target",
        "scenes": "Rendered performance by scene",
        "scene_column": "SCENE AND REPORTING WINDOWS",
        "fps_column": "RENDERED FPS",
        "time_column": "FRAME TIME · MS",
        "seconds": "s",
        "intervals": "windows",
        "psos": "peak queued PSOs",
        "capture": "capture",
        "median": "Median FPS",
        "p10": "P10 window FPS",
        "frame": "Median window mean (ms)",
        "warmup": "First full warm-up",
        "warm_metrics": "selected PSOs compiled",
        "warm_duration": "min",
        "method": "P10 is the 10th percentile of reporting-window FPS. Feng Shui uses four gameplay windows.",
        "coverage": "Scene rows cover different workloads. The night drive includes frame capture.",
        "memory": "GB",
        "validation": "Local validation",
        "weather": "Cyb3r · weather compute PSO",
        "gpu_test": "GPU test {passed}/{run} · verified in a normal launch",
        "weather_fps": "FPS gain unmeasured",
        "washington": "Washington Beach",
        "cross_build": "Kemerd {fps_low}–{fps_high} FPS · ≈+{estimate}% between builds",
        "head": "Head and hair visible {visible}/{runs} · 1080p · FG off",
    },
    "ru": {
        "months": "ЯНВ ФЕВ МАР АПР МАЙ ИЮН ИЮЛ АВГ СЕН ОКТ НОЯ ДЕК".split(),
        "stage": "ЭКСПЕРИМЕНТАЛЬНАЯ СБОРКА",
        "heading": "Производительность в Full HD",
        "pipeline": "внутреннее",
        "generation": "Генерация кадров выкл.",
        "cap": "лимит FPS",
        "road_check": "Дорожный замер · «Фэншуй»",
        "milestone": "Порог стабильности · не достигнут",
        "target": "Долгосрочная цель",
        "scenes": "FPS и время кадра по сценам",
        "scene_column": "СЦЕНА И ОКНА ЗАМЕРА",
        "fps_column": "FPS РЕНДЕРА",
        "time_column": "ВРЕМЯ КАДРА · МС",
        "seconds": "с",
        "intervals": "окон",
        "psos": "пик очереди PSO",
        "capture": "захват",
        "median": "Медиана FPS",
        "p10": "P10 FPS по окнам",
        "frame": "Медиана средних по окнам (мс)",
        "warmup": "Первый полный прогрев",
        "warm_metrics": "выбранных PSO подготовлено",
        "warm_duration": "мин",
        "method": "P10 — 10-й процентиль FPS по окнам. Для «Фэншуй» взяты четыре окна игрового процесса.",
        "coverage": "Строки отражают разные сцены и нагрузки. Ночной заезд включал захват кадров.",
        "memory": "ГБ",
        "validation": "Проверено на нашем ПК",
        "weather": "Cyb3r · вычислительный PSO погоды",
        "gpu_test": "Тест GPU {passed}/{run} · подтверждено при обычном запуске",
        "weather_fps": "Прирост FPS не измерен",
        "washington": "Вашингтон-Бич",
        "cross_build": "Kemerd {fps_low}–{fps_high} FPS · ≈+{estimate}% между сборками",
        "head": "Голова и волосы видны {visible}/{runs} · 1080p · FG выкл.",
    },
}


def number(value, language, digits=1, trim=False):
    formatted = f"{value:.{digits}f}"
    if trim:
        formatted = formatted.rstrip("0").rstrip(".")
    return formatted.replace(".", ",") if language == "ru" else formatted


def grouping(value, language):
    value = f"{value:,}"
    return value.replace(",", "\u202f") if language == "ru" else value


def date_caption(value, words):
    day = date.fromisoformat(value)
    return f"{day.day} {words['months'][day.month - 1]} {day.year}"


def box(fig, x, y, width, height, color):
    panel = FancyBboxPatch(
        (x, y),
        width,
        height,
        transform=fig.transFigure,
        boxstyle="round,pad=0,rounding_size=0.012",
        facecolor=color,
        edgecolor=BORDER,
        linewidth=0.8,
        zorder=-1,
    )
    fig.add_artist(panel)


def label(fig, x, y, text, size=12, color=TEXT, weight="normal", **kwargs):
    fig.text(
        x, y, text, fontsize=size, color=color, fontweight=weight, va="center", **kwargs
    )


def prepare_axis(axis, limits, ticks, rows):
    axis.set_xlim(*limits)
    axis.set_ylim(rows - 0.5, -0.5)
    axis.yaxis.set_visible(False)
    axis.xaxis.set_major_locator(FixedLocator(ticks))
    axis.tick_params(axis="x", length=0, pad=8, labelsize=10, colors=MUTED)
    axis.set_axisbelow(True)
    axis.grid(axis="x", color=GRID, linewidth=0.65)
    for spine in axis.spines.values():
        spine.set_visible(False)


def header(fig, data, language, words):
    profile = data["profile"]
    hardware = data["hardware"]
    unit = words["memory"]
    updated = date_caption(data["validation"]["date"], words)
    label(fig, 0.047, 0.955, "VIctory-Cyb3r", 26, CYAN, "bold", fontstyle="oblique")
    label(
        fig, 0.953, 0.953, f"{words['stage']}   ·   {updated}", 10, MUTED, "bold",
        ha="right",
    )
    label(fig, 0.046, 0.905, words["heading"], 30, TEXT, "bold")
    label(
        fig, 0.047, 0.870,
        f"{profile['output']}  ·  {profile['internal']} {words['pipeline']}  ·  "
        f"{profile['console']}  ·  {profile['upscaler']}  ·  {words['generation']}  ·  "
        f"{words['cap']} {profile['cap_fps']}",
        12.5,
    )
    label(
        fig, 0.047, 0.841,
        f"{hardware['cpu']}  ·  {hardware['gpu']} {hardware['vram_gb']} {unit} "
        f"({hardware['driver']})  ·  {hardware['ram_gb']} {unit} {hardware['ram_type']}  ·  "
        f"{hardware['benchmark_drive']}  ·  {hardware['os']}",
        12, MUTED,
    )
    latest = next(scene for scene in data["scenes"] if scene["id"] == "feng-shui")
    cards = (
        (words["road_check"], f"{number(latest['median_fps'], language, 2)} FPS", CYAN),
        (words["milestone"], f"{data['goals']['stable_fps']} FPS", TEXT),
        (words["target"], f"{data['goals']['target_fps']} FPS", CORAL),
    )
    for position, (caption, value, color) in enumerate(cards):
        x = 0.044 + position * 0.308
        box(fig, x, 0.737, 0.296, 0.076, CARD)
        label(fig, x + 0.017, 0.792, caption, 11, MUTED, "bold")
        label(fig, x + 0.017, 0.762, value, 24, color, "bold")


def scene_charts(fig, data, language, words):
    scenes = data["scenes"]
    plot_bottom = 0.442
    plot_height = 0.190
    fps_x, time_x = 0.358, 0.749
    box(fig, 0.044, 0.386, 0.912, 0.327, PANEL)
    label(fig, 0.063, 0.687, words["scenes"], 19, weight="bold")
    label(fig, 0.930, 0.687, date_caption(data["date"], words), 10, MUTED, "bold", ha="right")
    label(fig, 0.063, 0.655, words["scene_column"], 10, MUTED, "bold")
    label(fig, fps_x, 0.655, words["fps_column"], 10, CYAN, "bold")
    label(fig, time_x, 0.655, words["time_column"], 10, CORAL, "bold")

    fps = fig.add_axes([fps_x, plot_bottom, 0.356, plot_height], facecolor="none")
    frame_time = fig.add_axes([time_x, plot_bottom, 0.174, plot_height], facecolor="none")
    prepare_axis(fps, (0, 64), (0, 15, 30, 45, 60), len(scenes))
    prepare_axis(frame_time, (0, 94), (0, 20, 40, 60, 80), len(scenes))
    goal_colors = (CYAN, CORAL)
    goal_ticks = (data["goals"]["stable_fps"], data["goals"]["target_fps"])
    for goal, color in zip(goal_ticks, goal_colors):
        fps.axvline(goal, color=color, linewidth=1.1, linestyle=(0, (4, 4)), alpha=0.65)
    for tick in fps.get_xticklabels():
        if tick.get_text() in map(str, goal_ticks):
            tick.set_color(goal_colors[goal_ticks.index(int(tick.get_text()))])

    for row, scene in enumerate(scenes):
        y = plot_bottom + plot_height * (1 - (row + 0.5) / len(scenes))
        caption = (
            f"{scene['intervals']} {words['intervals']} / {scene['seconds']} {words['seconds']}"
            f"   ·   {words['psos']} {scene['peak_pso']}"
        )
        if scene.get("frame_capture"):
            caption += f"   ·   {words['capture']}"
        label(fig, 0.063, y + 0.005, scene[language], 13.2, TEXT, "bold")
        label(fig, 0.063, y - 0.009, caption, 9.2, MUTED)
        median = scene["median_fps"]
        p10 = scene["p10_fps"]
        mean_ms = scene["median_frame_ms"]
        fps.barh(row, median, height=0.54, color=CYAN, zorder=3)
        if p10 is not None:
            fps.plot(p10, row, "D", ms=6, color=TEXT, markerfacecolor=INK, zorder=5)
            fps.text(
                p10 - 1.15, row, number(p10, language), color=INK, fontsize=10,
                ha="right", va="center", fontweight="bold", zorder=5,
            )
        fps.text(
            median + 1.1, row, number(median, language, 2, trim=True), color=TEXT,
            fontsize=11, va="center", fontweight="bold", zorder=5,
            bbox=dict(facecolor=PANEL, edgecolor="none", pad=1.4),
        )
        frame_time.barh(row, mean_ms, height=0.54, color=CORAL, zorder=3)
        frame_time.text(
            mean_ms + 2.6, row, number(mean_ms, language), color=TEXT,
            fontsize=10.5, va="center", fontweight="bold", zorder=5,
        )

    label(fig, 0.064, 0.406, "■", 12, CYAN)
    label(fig, 0.079, 0.406, words["median"], 10, MUTED)
    label(fig, 0.212, 0.406, "◆", 11, TEXT)
    label(fig, 0.227, 0.406, words["p10"], 10, MUTED)
    label(fig, 0.749, 0.406, "■", 12, CORAL)
    label(fig, 0.764, 0.406, words["frame"], 9.5, MUTED)


def outcome_cards(fig, data, language, words):
    loading = data["loading"]
    warmup = data["warmup"]
    if len(loading) > 2:
        raise ValueError("The benchmark figure supports at most two loading comparisons.")
    for slot, measurement in enumerate(loading):
        x = 0.044 + slot * 0.462
        before = measurement["before_seconds"]
        after = measurement["after_seconds"]
        delta = (after - before) / before * 100
        change = f"{'−' if delta < 0 else '+'}{number(abs(delta), language)}%"
        box(fig, x, 0.255, 0.450, 0.106, CARD)
        label(fig, x + 0.018, 0.336, measurement[language], 14, TEXT, "bold")
        label(
            fig, x + 0.017, 0.302,
            f"{number(before, language, 2)} → {number(after, language, 2)} {words['seconds']}",
            23, TEXT, "bold",
        )
        label(fig, x + 0.299, 0.302, change, 19, CYAN if delta < 0 else CORAL, "bold")
        label(fig, x + 0.018, 0.273, measurement[f"note_{language}"], 10, MUTED)

    if len(loading) == 1:
        x = 0.506
        box(fig, x, 0.255, 0.450, 0.106, CARD)
        label(fig, x + 0.018, 0.336, words["warmup"], 14, TEXT, "bold")
        label(
            fig, x + 0.017, 0.302,
            f"{grouping(warmup['compiled'], language)} / {grouping(warmup['selected'], language)}",
            23, TEXT, "bold",
        )
        label(
            fig, x + 0.299, 0.302,
            f"{number(warmup['minutes'], language)} {words['warm_duration']}", 19, CORAL, "bold",
        )
        label(fig, x + 0.018, 0.273, words["warm_metrics"], 10, MUTED)


def validation_panel(fig, data, language, words):
    validation = data["validation"]
    weather = validation["weather"]
    beach = validation["washington_beach"]
    date_and_drive = f"{date_caption(validation['date'], words)}   ·   {validation['drive']}"
    box(fig, 0.044, 0.095, 0.912, 0.137, PANEL)
    label(fig, 0.063, 0.211, words["validation"], 17, weight="bold")
    label(fig, 0.930, 0.211, date_and_drive, 10, MUTED, "bold", ha="right")

    label(fig, 0.063, 0.180, words["weather"], 13, TEXT, "bold")
    selected = weather["selected"]
    acceptance = f"{weather['before_accepted']}/{selected} → {weather['after_accepted']}/{selected}"
    label(fig, 0.063, 0.151, acceptance, 21, CYAN, "bold")
    test = words["gpu_test"].format(passed=weather["gpu_tests_passed"], run=weather["gpu_tests_run"])
    label(fig, 0.063, 0.124, test, 9.5, MUTED)
    label(fig, 0.063, 0.107, words["weather_fps"], 9.5, MUTED)

    label(fig, 0.518, 0.180, f"{beach['runtime']} · {words['washington']}", 13, TEXT, "bold")
    medians = " / ".join(number(fps, language, 2, trim=True) for fps in beach["median_fps"])
    label(fig, 0.518, 0.151, f"{medians} FPS", 21, CORAL, "bold")
    fps_low, fps_high = (number(fps, language) for fps in beach["kemerd_fps"])
    cross_build = words["cross_build"].format(
        fps_low=fps_low, fps_high=fps_high, estimate=beach["estimate_percent"],
    )
    head = words["head"].format(visible=beach["head_and_hair_visible"], runs=beach["observed_runs"])
    label(fig, 0.518, 0.124, cross_build, 9.5, MUTED)
    label(fig, 0.518, 0.107, head, 9.5, MUTED)


def render(data, language):
    words = LANGUAGES[language]
    fig = plt.figure(figsize=(14, 11.4), facecolor=BACKGROUND, layout=None)
    header(fig, data, language, words)
    scene_charts(fig, data, language, words)
    outcome_cards(fig, data, language, words)
    validation_panel(fig, data, language, words)
    label(fig, 0.048, 0.068, words["method"], 10, MUTED)
    label(fig, 0.048, 0.048, words["coverage"], 10, MUTED)
    if len(data["loading"]) == 2:
        warmup = data["warmup"]
        summary = (
            f"{words['warmup']} · {grouping(warmup['compiled'], language)} / "
            f"{grouping(warmup['selected'], language)} PSO · "
            f"{number(warmup['minutes'], language)} {words['warm_duration']}"
        )
        label(fig, 0.048, 0.026, summary, 10, MUTED)
    name = "frame-pacing.png" if language == "en" else "frame-pacing.ru.png"
    fig.savefig(DOCS / "media" / name, dpi=150, facecolor=BACKGROUND)
    plt.close(fig)


if __name__ == "__main__":
    snapshot = json.loads((DOCS / "benchmark-data.json").read_text(encoding="utf-8"))
    for locale in LANGUAGES:
        render(snapshot, locale)
