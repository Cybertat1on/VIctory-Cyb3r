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
        "heading": "Current target · Series X at 1440p",
        "pipeline": "internal",
        "generation": "Frame generation off",
        "cap": "FPS cap",
        "goals": "Stability milestone / long-term goal",
        "goal_state": "Heavy scenes remain below 30 rendered FPS",
        "series_x_results": "Series X scene tests",
        "series_x_method": "P99 frame time shown as the median of one-second windows",
        "milliseconds": "ms",
        "scenes": "Full HD control · performance by scene",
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
        "validation": "Additional local validation",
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
        "heading": "Текущий профиль · Series X в 1440p",
        "pipeline": "внутреннее",
        "generation": "Генерация кадров выкл.",
        "cap": "лимит FPS",
        "goals": "Порог стабильности / долгосрочная цель",
        "goal_state": "Тяжёлые сцены пока ниже 30 FPS рендера",
        "series_x_results": "Замеры сцен на Series X",
        "series_x_method": "P99 времени кадра — медиана значений по секундным окнам",
        "milliseconds": "мс",
        "scenes": "Контроль Full HD · FPS и время кадра",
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
        "validation": "Дополнительные проверки на нашем ПК",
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
    profile = data["series_x"]
    hardware = data["hardware"]
    unit = words["memory"]
    updated = date_caption(profile["date"], words)
    label(fig, 0.047, 0.964, "VIctory-Cyb3r", 26, CYAN, "bold", fontstyle="oblique")
    label(
        fig, 0.953, 0.964, f"{words['stage']}   ·   {updated}", 10, MUTED, "bold",
        ha="right",
    )
    label(fig, 0.046, 0.921, words["heading"], 30, TEXT, "bold")
    label(
        fig, 0.047, 0.888,
        f"{profile['output']}  ·  {profile['internal']} {words['pipeline']}  ·  "
        f"{profile['upscaler']}  ·  {words['generation']}",
        12.5,
    )
    label(
        fig, 0.047, 0.863,
        f"{hardware['cpu']}  ·  {hardware['gpu']} {hardware['vram_gb']} {unit} "
        f"({hardware['driver']})  ·  {hardware['ram_gb']} {unit} {hardware['ram_type']}  ·  "
        f"{profile['drive']}  ·  {hardware['os']}",
        12, MUTED,
    )


def series_x_chart(fig, data, language, words):
    profile = data["series_x"]
    goals = data["goals"]
    scenes = profile["scenes"]
    plot_x, plot_bottom, plot_height = 0.345, 0.692, 0.077
    box(fig, 0.044, 0.632, 0.912, 0.203, PANEL)
    label(fig, 0.063, 0.813, words["series_x_results"], 19, weight="bold")
    label(fig, 0.930, 0.813, profile["runtime"], 12, CORAL, "bold", ha="right")
    label(fig, plot_x, 0.785, words["fps_column"], 10, CYAN, "bold")
    axis = fig.add_axes([plot_x, plot_bottom, 0.295, plot_height], facecolor="none")
    prepare_axis(axis, (0, 32), (0, 10, 20, 30), len(scenes))
    axis.axvline(goals["stable_fps"], color=CYAN, linewidth=1.1, linestyle=(0, (4, 4)))

    for row, scene in enumerate(scenes):
        y = plot_bottom + plot_height * (1 - (row + 0.5) / len(scenes))
        low, high = (number(fps, language) for fps in scene["range_fps"])
        p99 = number(scene["p99_frame_ms"], language, 2, trim=True)
        long_frames = number(scene["intervals_over_100_ms_percent"], language, 2)
        units = words["milliseconds"]
        label(fig, 0.063, y + 0.007, scene[language], 13.2, TEXT, "bold")
        context = f"{low}–{high} FPS   ·   P99 {p99} {units}   ·   {long_frames}% >100 {units}"
        label(fig, 0.063, y - 0.007, context, 9.7, MUTED)
        fps = scene["median_fps"]
        axis.barh(row, fps, height=0.54, color=CYAN, zorder=3)
        axis.text(
            fps + 0.8, row, number(fps, language), color=TEXT, fontsize=11,
            va="center", fontweight="bold", zorder=5,
        )

    box(fig, 0.665, 0.677, 0.266, 0.097, CARD)
    label(fig, 0.680, 0.753, words["goals"], 9.5, MUTED, "bold")
    label(fig, 0.680, 0.724, f"{goals['stable_fps']} / {goals['target_fps']} FPS", 20, CORAL, "bold")
    label(fig, 0.680, 0.698, words["goal_state"], 9, MUTED)
    label(fig, 0.063, 0.650, words["series_x_method"], 10, MUTED)


def scene_charts(fig, data, language, words):
    scenes = data["scenes"]
    profile = data["profile"]
    plot_bottom = 0.376
    plot_height = 0.162
    fps_x, time_x = 0.358, 0.749
    box(fig, 0.044, 0.328, 0.912, 0.284, PANEL)
    label(fig, 0.063, 0.588, words["scenes"], 19, weight="bold")
    old_context = f"{date_caption(data['date'], words)}   ·   {data['hardware']['benchmark_drive']}"
    label(fig, 0.930, 0.588, old_context, 10, MUTED, "bold", ha="right")
    old_profile = (
        f"{profile['output']}   ·   {profile['internal']} {words['pipeline']}   ·   {profile['console']}   ·   "
        f"{profile['upscaler']}   ·   {words['generation']}   ·   {words['cap']} {profile['cap_fps']}"
    )
    label(fig, 0.063, 0.570, old_profile, 10, MUTED)
    label(fig, 0.063, 0.550, words["scene_column"], 10, MUTED, "bold")
    label(fig, fps_x, 0.550, words["fps_column"], 10, CYAN, "bold")
    label(fig, time_x, 0.550, words["time_column"], 10, CORAL, "bold")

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
        label(fig, 0.063, y + 0.004, scene[language], 13.2, TEXT, "bold")
        label(fig, 0.063, y - 0.008, caption, 9.2, MUTED)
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

    label(fig, 0.064, 0.345, "■", 12, CYAN)
    label(fig, 0.079, 0.345, words["median"], 10, MUTED)
    label(fig, 0.212, 0.345, "◆", 11, TEXT)
    label(fig, 0.227, 0.345, words["p10"], 10, MUTED)
    label(fig, 0.749, 0.345, "■", 12, CORAL)
    label(fig, 0.764, 0.345, words["frame"], 9.5, MUTED)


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
        box(fig, x, 0.217, 0.450, 0.090, CARD)
        label(fig, x + 0.018, 0.286, measurement[language], 14, TEXT, "bold")
        label(
            fig, x + 0.017, 0.257,
            f"{number(before, language, 2)} → {number(after, language, 2)} {words['seconds']}",
            23, TEXT, "bold",
        )
        label(fig, x + 0.299, 0.257, change, 19, CYAN if delta < 0 else CORAL, "bold")
        label(fig, x + 0.018, 0.232, measurement[f"note_{language}"], 10, MUTED)

    if len(loading) == 1:
        x = 0.506
        box(fig, x, 0.217, 0.450, 0.090, CARD)
        label(fig, x + 0.018, 0.286, words["warmup"], 14, TEXT, "bold")
        label(
            fig, x + 0.017, 0.257,
            f"{grouping(warmup['compiled'], language)} / {grouping(warmup['selected'], language)}",
            23, TEXT, "bold",
        )
        label(
            fig, x + 0.299, 0.257,
            f"{number(warmup['minutes'], language)} {words['warm_duration']}", 19, CORAL, "bold",
        )
        label(fig, x + 0.018, 0.232, words["warm_metrics"], 10, MUTED)


def validation_panel(fig, data, language, words):
    validation = data["validation"]
    weather = validation["weather"]
    beach = validation["washington_beach"]
    date_and_drive = f"{date_caption(validation['date'], words)}   ·   {validation['drive']}"
    box(fig, 0.044, 0.081, 0.912, 0.117, PANEL)
    label(fig, 0.063, 0.180, words["validation"], 17, weight="bold")
    label(fig, 0.930, 0.180, date_and_drive, 10, MUTED, "bold", ha="right")

    label(fig, 0.063, 0.153, words["weather"], 13, TEXT, "bold")
    selected = weather["selected"]
    acceptance = f"{weather['before_accepted']}/{selected} → {weather['after_accepted']}/{selected}"
    label(fig, 0.063, 0.129, acceptance, 21, CYAN, "bold")
    test = words["gpu_test"].format(passed=weather["gpu_tests_passed"], run=weather["gpu_tests_run"])
    label(fig, 0.063, 0.106, test, 9.5, MUTED)
    label(fig, 0.063, 0.091, words["weather_fps"], 9.5, MUTED)

    label(fig, 0.518, 0.153, f"{beach['runtime']} · {words['washington']}", 13, TEXT, "bold")
    medians = " / ".join(number(fps, language, 2, trim=True) for fps in beach["median_fps"])
    label(fig, 0.518, 0.129, f"{medians} FPS", 21, CORAL, "bold")
    fps_low, fps_high = (number(fps, language) for fps in beach["kemerd_fps"])
    cross_build = words["cross_build"].format(
        fps_low=fps_low, fps_high=fps_high, estimate=beach["estimate_percent"],
    )
    head = words["head"].format(visible=beach["head_and_hair_visible"], runs=beach["observed_runs"])
    label(fig, 0.518, 0.106, cross_build, 9.5, MUTED)
    label(fig, 0.518, 0.091, head, 9.5, MUTED)


def render(data, language):
    words = LANGUAGES[language]
    fig = plt.figure(figsize=(14, 13.4), facecolor=BACKGROUND, layout=None)
    header(fig, data, language, words)
    series_x_chart(fig, data, language, words)
    scene_charts(fig, data, language, words)
    outcome_cards(fig, data, language, words)
    validation_panel(fig, data, language, words)
    label(fig, 0.048, 0.058, words["method"], 10, MUTED)
    label(fig, 0.048, 0.041, words["coverage"], 10, MUTED)
    if len(data["loading"]) == 2:
        warmup = data["warmup"]
        summary = (
            f"{words['warmup']} · {grouping(warmup['compiled'], language)} / "
            f"{grouping(warmup['selected'], language)} PSO · "
            f"{number(warmup['minutes'], language)} {words['warm_duration']}"
        )
        label(fig, 0.048, 0.022, summary, 10, MUTED)
    name = "frame-pacing.png" if language == "en" else "frame-pacing.ru.png"
    fig.savefig(DOCS / "media" / name, dpi=150, facecolor=BACKGROUND)
    plt.close(fig)


if __name__ == "__main__":
    snapshot = json.loads((DOCS / "benchmark-data.json").read_text(encoding="utf-8"))
    for locale in LANGUAGES:
        render(snapshot, locale)
