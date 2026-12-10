#!/usr/bin/env python3
"""Genera los frames .mock del instalador TUI de Kinder OS (Nothing Dark).

Anfitrión: tty1 del live ISO (fbcon, TERM=linux, 16 colores).
Uso: python3 gen_frames.py [DIR]   (default: ./frames)
"""
import sys
from pathlib import Path

SKILL = Path.home() / "Proyectos/kinderOS/.agents/skills/tui-design/scripts"
sys.path.insert(0, str(SKILL))
from mockkit import Canvas, Col, bar, chip as chip_run, width as w  # noqa: E402


def leader_row(c, x, y, parts, right_text, x_end):
    """Partes a la izquierda + puntos de relleno + texto alineado en x_end."""
    xe = c.runs(x, y, parts)
    rt = w(right_text)
    dots = max(1, (x_end - rt) - xe - 2)
    c.text(xe, y, "·" * dots, "fg.faint")
    c.rtext(x_end, y, right_text, "fg.faint")

CAPS = "attrs=bold,inverse colors=16 glyphs=unicode widgets=prompt,menu,form,progress,modal source=code"
THEME = str(Path(__file__).parent / "nothing-dark.json")
OUT = Path(sys.argv[1] if len(sys.argv) > 1 else Path(__file__).parent / "frames")

# ── Logo dot-matrix "KINDER OS" (5 filas, todo single-width) ─────────────────
FONT = {
    "K": ["█   █", "█  █ ", "██   ", "█  █ ", "█   █"],
    "I": ["███", " █ ", " █ ", " █ ", "███"],
    "N": ["█   █", "██  █", "█ █ █", "█  ██", "█   █"],
    "D": ["███ ", "█  █", "█  █", "█  █", "███ "],
    "E": ["████", "█   ", "███ ", "█   ", "████"],
    "R": ["████", "█  █", "████", "█ █ ", "█  █"],
    "O": [" ███ ", "█   █", "█   █", "█   █", " ███ "],
    "S": [" ████", "█    ", " ███ ", "    █", "████ "],
}


def logo_rows(text="KINDER OS", word_gap=3, letter_gap=1):
    words = text.split(" ")
    rows = [""] * 5
    for wi, word in enumerate(words):
        if wi:
            for i in range(5):
                rows[i] += " " * word_gap
        for li, ch in enumerate(word):
            if li:
                for i in range(5):
                    rows[i] += " " * letter_gap
            for i in range(5):
                rows[i] += FONT[ch][i]
    return rows


LOGO = logo_rows()
LOGO_W = max(len(r) for r in LOGO)


def chrome(c, phase, title=None, note_versions=True):
    """Banda de marca (fila 0) + fila de fase. Devuelve el body y el y del keybar."""
    hdr, rest = c.rect.take(1, "top")
    if phase is None:  # portada
        c.band(0, [(" KINDER OS · INSTALADOR ", "fg.title bold")],
               [("v1.0.0 ", "fg.muted")], region="header")
    else:
        n, total = phase
        seg = "".join(bar(n / total, 8))
        c.band(0, [(" KINDER OS · INSTALADOR ", "fg.title bold")],
               [(f"PASO {n}/{total}  ", "fg.muted"), (seg, "accent.secondary")],
               region="header")
        sub, body = rest.take(1, "top")
        c.band(sub.y, [(f"{n} · {title} ", "fg.title bold")], bg=None)
        return body
    return rest


# ── Pantallas ────────────────────────────────────────────────────────────────

def scr_portada(c, state):
    body = chrome(c, None)
    upper, lower = body.split_v([10, "*"])
    y = upper.y + 2
    for row in LOGO:
        c.text((c.cols - LOGO_W) // 2, y, row, "fg.title bold")
        y += 1
    c.center(upper, lines=[
        "",
        ("Asistente de instalación · Nothing OS", "fg.muted"),
        ("Nada se escribirá en el disco hasta que confirmes el último paso.", "fg.faint"),
    ]) if False else None
    # texto bajo el logo (colocado a mano para no duplicar)
    ly = upper.y + 2 + 5
    c.rtext(c.cols, ly + 1, "Asistente de instalación · tty1 · 16 colores", "fg.muted") if False else None
    checks = [
        ("ok", "Ejecutando como root", "root"),
        ("ok", "Herramientas del medio live", "14/14"),
        ("ok", "Repositorio offline", "/opt/repo"),
        ("ok", "Modo de arranque", "UEFI"),
        ("ok", "Medio live excluido de discos", "/dev/sda"),
        ("ok", "Discos disponibles para instalar", "1"),
        ("ok", "gum presente (menús interactivos)", "1.2.7"),
        ("ok", "Consola tty1 · 16 colores", "eurlatgr"),
    ]
    if c.cols >= 100:
        checks_r, medio_r = lower.split_h([76, "*"], gap=1)
        medio = c.panel(medio_r, "MEDIO LIVE", role="panel", fill="bg.surface")
        c.kv(medio.x + 1, medio.y + 1, [
            ("ISO", "kinder-os-2026.12.07"),
            ("KERNEL", "live 6.12.4-cachyos"),
            ("RAM", "16 GiB"),
            ("RED", "conectada (eth0)"),
            ("TTY", "tty1 · eurlatgr"),
        ], key_w=8)
        lower = checks_r
    inner = c.panel(lower, "COMPROBACIONES PREVIAS (6)", role="panel", fill="bg.surface")
    cy = inner.y
    for st, txt, val in checks:
        g, tok = c.status(st)
        leader_row(c, inner.x + 1, cy, [(f"{g} ", tok), (txt, "fg.muted")],
                   val, inner.right - 1)
        cy += 1
    c.lines(inner.x + 1, cy, ["Los datos del disco y del medio se detectan al arrancar."], spec="fg.faint")
    c.keybar(c.rows - 1, [("enter", "comenzar")], right=[("?", "ayuda")], region="keybar")
    c.note("datos de comprobaciones, medio y disco: valores de ejemplo del preflight real (install.sh L310)")


def scr_disco(c, state):
    body = chrome(c, (1, 8), "DISCO")
    _, msg, keys = body.split_v(["*", 1, 1])
    disks = [
        ("nvme0n1", "476G", "Samsung 980", "Windows 11 · NTFS · 1 partición"),
        ("sdb", "2.0T", "WD Elements", "vacío"),
    ]
    if state == "empty":
        inner = c.panel(body, "DISCOS (0)", role="list", focus=True)
        c.center(inner, lines=[
            "",
            ("▲", "status.warning bold"),
            ("No hay discos disponibles para instalar.", "fg.default"),
            ("Conecta un disco interno y pulsa r para reescanear.", "fg.muted"),
        ])
        c.keybar(keys.y, [("r", "reescanear"), ("q", "salir")], right=[], region="keybar")
        c.message(msg.y, "warn", "Ningún disco interno detectado", None)
        return
    n = len(disks)
    lst_r, det_r = body.split_v([n + 4, "*"])
    inner = c.panel(lst_r, f"DISCOS ({n})", role="list", focus=True)
    c.table(inner, columns=[
        Col("", 2), Col("DEV", 9, spec="fg.muted"), Col("TAMAÑO", 7, "r", spec="fg.muted"),
        Col("MODELO", 15, spec="fg.muted"), Col("CONTENIDO ACTUAL", None, spec="fg.muted"),
    ], selected=0, cursor=">", rows=[["", d, sz, m, ct] for d, sz, m, ct in disks])
    det = c.panel(det_r, "DISCO SELECCIONADO", role="panel", fill="bg.surface")
    c.kv(det.x + 1, det.y + 1, [
        ("MODELO", "Samsung 980 PRO 1TB (NVMe)"),
        ("PARTICIONES", "2 · ESP 100M + C: 475G NTFS"),
        ("INTERFAZ", "NVMe · PCIe 3.0 x4"),
    ], key_w=14)
    c.runs(det.x + 1, det.y + 5, [chip_run(" SE BORRA ", "status.error bold"),
                                  ("  y se reinstala desde cero", "fg.muted")])
    c.keybar(keys.y, [("↑↓", "elegir"), ("enter", "confirmar")], right=[("?", "ayuda")], region="keybar")
    c.note("discos, modelos, particiones y contenido: datos de ejemplo inventados")


def scr_cuenta(c, state):
    body = chrome(c, (2, 8), "CUENTA")
    _, msg, keys = body.split_v(["*", 1, 1])
    form_r, rules_r = body.split_v([12, "*"])
    inner = c.panel(form_r, "USUARIO Y SECRETS", role="form", focus=True)
    active = 3 if state == "normal" else 3
    fields = [
        ("USUARIO", "andrea", False),
        ("HOSTNAME", "kindernos", False),
        ("CONTRASEÑA", "*" * 8, False),
        ("CONFIRMAR", "", True),
        ("LUKS", "*" * 8, False),
        ("LUKS CONF.", "*" * 8, False),
    ]
    fy = inner.y + 1
    for i, (k, v, act) in enumerate(fields):
        if i == active:
            c.fill(inner.x, fy, inner.w, 1, "on:selection.bg")
            c.runs(inner.x + 1, fy, [(f"{k:<12}", "selection.fg bold"),
                                     (v + " " if v else "(repítela) ", "selection.fg"),
                                     ("← edita", "selection.fg")])
        else:
            spec = "fg.muted"
            vtxt = v
            if i == 3 and state == "error":
                spec = "status.error"
                vtxt = "*" * 9
            c.runs(inner.x + 1, fy, [(f"{k:<12}", "fg.muted"), (vtxt, spec)])
        fy += 1
    c.lines(inner.x + 1, fy + 1, ["La contraseña de LUKS cifra el disco completo (LUKS2)."], spec="fg.faint")
    rules = c.panel(rules_r, "REGLAS", role="panel", fill="bg.surface")
    c.lines(rules.x + 1, rules.y + 1, [
        "· usuario: minúsculas, dígitos, «-» y «_»; no empieza por dígito",
        "· hostname: RFC 1123, máx. 63 caracteres",
        "· contraseñas: mínimo 8 caracteres",
        "· la contraseña de LUKS se pide aparte del usuario",
    ], spec="fg.faint")
    c.keybar(keys.y, [("↑↓", "campo"), ("enter", "editar"), ("esc", "atrás")],
             right=[("?", "ayuda")], region="keybar")
    if state == "error":
        c.message(msg.y, "error", "Las contraseñas no coinciden · enter para corregir", None)
    else:
        c.message(msg.y, None, "Mínimo 8 caracteres · solo minúsculas en el usuario", None)
    c.note("valores del formulario: ejemplo inventado")


def scr_sistema(c, state):
    body = chrome(c, (3, 8), "SISTEMA")
    _, msg, keys = body.split_v(["*", 1, 1])
    form_r, eff_r = body.split_v([9, "*"])
    inner = c.panel(form_r, "COMPOSITOR · TERMINAL · DISCO · ARRANQUE", role="form", focus=True)
    fields = [
        ("COMPOSITOR", "niri"),
        ("TERMINAL", "foot"),
        ("ARCHIVOS", "btrfs + LUKS2"),
        ("ARRANQUE", "systemd-boot (UEFI)"),
    ]
    fy = inner.y + 1
    for i, (k, v) in enumerate(fields):
        if i == 0:
            c.fill(inner.x, fy, inner.w, 1, "on:selection.bg")
            c.runs(inner.x + 1, fy, [(f"{k:<11}", "selection.fg bold"), (v + "  ", "selection.fg"),
                                     ("◂ ▸", "selection.fg")])
        else:
            c.runs(inner.x + 1, fy, [(f"{k:<11}", "fg.muted"), (v + "  ", "fg.default"),
                                     ("◂ ▸", "fg.faint")])
        fy += 1
    eff = c.panel(eff_r, "SE INSTALARÁN", role="panel", fill="bg.surface")
    c.kv(eff.x + 1, eff.y + 1, [
        ("niri", "45 paquetes · session niri"),
        ("foot", "12 paquetes · terminfo foot-terminfo"),
        ("btrfs", "btrfs-progs + subvolúmenes @ @home @log @pkg"),
        ("systemd-boot", "sin grub · entradas con microcódigo"),
    ], key_w=14)
    c.lines(eff.x + 1, eff.y + 6, ["El gestor de arranque cae a GRUB si el medio arranca en modo BIOS."], spec="fg.faint")
    c.keybar(keys.y, [("↑↓", "campo"), ("◂▸", "cambiar"), ("esc", "atrás")],
             right=[("?", "ayuda")], region="keybar")
    c.message(msg.y, None, "Solo GRUB está disponible en modo BIOS", None)
    c.note("recuentos de paquetes: ejemplo inventado")


def scr_resumen(c, state):
    body = chrome(c, (4, 8), "RESUMEN")
    _, msg, keys = body.split_v(["*", 1, 1])
    sum_r, tree_r = body.split_v([13, "*"])
    inner = c.panel(sum_r, "TODO LISTO PARA INSTALAR", role="form", focus=True)
    rows = [
        ("DISCO", "/dev/nvme0n1 · Samsung 980 · 476G"),
        ("CONTENIDO", "ahora: Windows 11 · NTFS · 476G"),
        ("HOSTNAME", "kindernos"),
        ("USUARIO", "andrea · shell fish"),
        ("SISTEMA", "niri + foot · btrfs + LUKS2"),
        ("ARRANQUE", "systemd-boot (UEFI)"),
        ("KERNEL", "linux-cachyos (autodetectado)"),
        ("PAQUETES", "214 obligatorios · 12 opcionales AUR"),
    ]
    y = inner.y + 1
    for i, (k, v) in enumerate(rows):
        if i == 0:
            c.fill(inner.x, y, inner.w, 1, "on:selection.bg")
            c.runs(inner.x + 1, y, [("> ", "selection.fg bold"), (f"{k:<10}", "selection.fg bold"),
                                    (v, "selection.fg"), ("   enter edita", "selection.fg")])
        else:
            c.runs(inner.x + 1, y, [(f"{k:<10}", "fg.muted"), (v, "fg.default")])
        y += 1
    c.lines(inner.x + 1, y + 1, ["Nada se ha escrito todavía; instalar pide confirmación final."], spec="fg.faint")
    tree = c.panel(tree_r, "EL DISCO HOY (se borra)", role="tree", fill="bg.surface")
    c.tree(tree, nodes=[("nvme0n1 · 476G", [
        "p1 · ESP · 100M · FAT32",
        "p5 · Windows C: · 475G · NTFS",
    ])], selected=None)
    c.keybar(keys.y, [("↑↓", "campo"), ("enter", "editar"), ("i", "instalar")],
             right=[("?", "ayuda")], region="keybar")
    c.note("valores y árbol de particiones: ejemplo inventado")


def scr_confirmar(c, state):
    body = chrome(c, (4, 8), "RESUMEN")
    inner = c.panel(body, "TODO LISTO PARA INSTALAR", role="form")
    rows = ["DISCO        /dev/nvme0n1 · Samsung 980 · 476G",
            "HOSTNAME     kindernos", "USUARIO      andrea"]
    y = inner.y + 1
    for r in rows:
        c.text(inner.x + 1, y, r, "fg.muted")
        y += 1
    c.fade()
    ov = c.overlay(56, 9, "¿INSTALAR AHORA?", role="modal",
                   hints=[("enter", "instalar"), ("esc", "volver")])
    c.runs(ov.x + 1, ov.y, [(" SE BORRA ", "fg.on-accent on:status.error bold"),
                            ("  /dev/nvme0n1", "fg.default bold")])
    c.lines(ov.x + 1, ov.y + 1, [
        "Se perderá todo, sin recuperación.",
        ("(ahora: Windows 11 · NTFS · 476G)", "fg.faint"),
        "",
        "El nuevo sistema arrancará desde el disco.",
    ])
    c.note("resumen atenuado bajo el modal; datos de ejemplo")


def scr_progreso(c, state):
    body = chrome(c, (6, 8), "PAQUETES")
    top, mid, msg, keys = body.split_v([5, "*", 1, 1])
    lower = mid
    g, tok = c.status("running")
    c.runs(top.x + 2, top.y + 0, [(f"{g} ", "accent.primary bold"),
                                  ("instalando linux-cachyos-6.12.4-2", "fg.default")])
    c.gauge(top.x + 2, top.y + 2, 44 if c.cols < 100 else 76, 0.42, label_w=5, ramp=("ramp.low", "ramp.mid", "ramp.high"))
    c.rtext(body.right - 1, top.y + 2, "4 min", "fg.faint")

    log_w = 44 if c.cols >= 100 else 40
    logr, rostr = lower.split_h([log_w, "*"], gap=1)
    inner = c.panel(logr, "REGISTRO EN VIVO", role="log", fill="bg.surface")
    lines = [
        ("(212/214) ", "fg.faint"), ("cachyos-keyring 2.0.5", "fg.muted"),
        ("(211/214) ", "fg.faint"), ("cachyos-fish-config 1.2.0", "fg.muted"),
        ("(210/214) ", "fg.faint"), ("linux-cachyos headers", "fg.muted"),
        ("(209/214) ", "fg.faint"), ("nvidia-utils (opcional)", "fg.muted"),
        ("(208/214) ", "fg.faint"), ("zen-browser-bin (opcional)", "fg.muted"),
        ("14:02:01  ", "fg.faint"), ("resolviendo dependencias", "fg.faint"),
    ]
    y = inner.y + 1
    for i in range(0, len(lines), 2):
        c.runs(inner.x + 1, y, [lines[i], lines[i + 1]])
        y += 1
    paso = c.panel(rostr, "PASOS (8)", role="list")
    pasos = [("ok", "1 · disco"), ("ok", "2 · cuenta"), ("ok", "3 · sistema"),
             ("ok", "4 · resumen"), ("ok", "5 · partición"), ("running", "6 · paquetes"),
             ("pending", "7 · configuración"), ("pending", "8 · listo")]
    dur = ["0:12", "0:31", "0:07", "0:44", "1:06", "4:12", "—", "—"]
    py = paso.y + 1
    for i, (st, txt) in enumerate(pasos):
        if st == "pending":
            parts = [("· ", "fg.faint"), (txt, "fg.faint")]
        else:
            gl, tk = c.status(st)
            spec = "fg.default bold" if st == "running" else "fg.muted"
            parts = [(f"{gl} ", tk), (txt, spec)]
        leader_row(c, paso.x + 1, py, parts, dur[i], paso.right)
        py += 1
    c.selected(paso.rid, 5)

    c.keybar(keys.y, [("l", "registro completo"), ("ctrl+c", "cancelar (limpia)")],
             right=[], region="keybar")
    c.message(msg.y, None, "No apagues el equipo durante la instalación", None)
    c.note("porcentaje, tiempos y líneas de registro: ejemplo inventado")


def scr_fallo(c, state):
    body = chrome(c, (7, 8), "CONFIGURACIÓN")
    _, msg, keys = body.split_v(["*", 1, 1])
    top_r, log_r = body.split_v([8, "*"])
    inner = c.panel(top_r, "ERROR EN EL PASO 7", role="log", focus=True)
    c.runs(inner.x + 1, inner.y + 1, [chip_run(" FALLÓ ", "status.error bold"),
                                      ("  mkinitcpio falló en el chroot (código 1)", "fg.default")])
    c.lines(inner.x + 1, inner.y + 3, [
        "Los discos siguen montados en /mnt: no reinicies todavía.",
        "Causa probable: hook sd-encrypt sin cryptsetup en el destino.",
    ])
    tail = c.panel(log_r, "REGISTRO · ÚLTIMAS 4 LÍNEAS", role="log", fill="bg.surface")
    c.lines(tail.x + 1, tail.y + 1, [
        (":: building image 'default'", "fg.muted"),
        (":: ERROR: hook 'sd-encrypt' not found", "status.error"),
        (":: generating '/boot/initramfs-linux.img'", "fg.muted"),
        ("mkinitcpio: fallo al generar imagen", "status.error"),
    ])
    c.keybar(keys.y, [("enter", "reintentar paso"), ("l", "registro completo"), ("ctrl+c", "salir (limpia)")],
             right=[], region="keybar")
    c.message(msg.y, "info", "Nada se perdió: el paso se repite sobre el mismo estado", None)
    c.note("causa, rutas de registro y líneas: ejemplo inventado")


def scr_fin(c, state):
    body = chrome(c, (8, 8), "LISTO")
    _, msg, keys = body.split_v(["*", 1, 1])
    top_r, nxt_r = body.split_v([11, "*"])
    inner = c.panel(top_r, "INSTALACIÓN COMPLETADA", role="panel", focus=True)
    c.runs(inner.x + 1, inner.y + 1, [("✓ ", "status.success bold"),
                                      ("Kinder OS instalado", "fg.title bold")])
    ky = c.kv(inner.x + 1, inner.y + 3, [
        ("DESTINO", "/dev/nvme0n1 · systemd-boot · LUKS2"),
        ("USUARIO", "andrea"),
        ("KERNEL", "linux-cachyos"),
    ], key_w=10)
    c.lines(inner.x + 1, ky + 1, [
        "Discos desmontados, LUKS cerrado y sincronizado.",
        "Puedes retirar el medio live antes de reiniciar.",
    ], spec="fg.faint")
    nxt = c.panel(nxt_r, "QUÉ SIGUE", role="panel", fill="bg.surface")
    c.kv(nxt.x + 1, nxt.y + 1, [
        ("ARRANQUE", "tuigreet → sesión niri"),
        ("ACTUALIZAR", "pacman -Syu"),
        ("DOTFILES", "~/.config desplegado desde el medio"),
        ("NOTAS", "~/Notas · bóveda lista en el primer arranque"),
    ], key_w=12)
    c.keybar(keys.y, [("enter", "reiniciar ahora"), ("esc", "salir sin reiniciar")],
             right=[], region="keybar")
    c.message(msg.y, "ok", "8/8 pasos completados", None)
    c.note("valores y ruta de post-instalación: ejemplo")


SCREENS = {
    "portada": (scr_portada, ["normal"], None),
    "disco": (scr_disco, ["normal", "empty"], None),
    "cuenta": (scr_cuenta, ["normal", "error"], None),
    "sistema": (scr_sistema, ["normal"], None),
    "resumen": (scr_resumen, ["normal"], None),
    "confirmar": (scr_confirmar, ["normal"], None),
    "progreso": (scr_progreso, ["busy"], None),
    "fallo": (scr_fallo, ["error"], None),
    "fin": (scr_fin, ["normal"], None),
}

from mockkit import matrix  # noqa: E402


def main():
    total = []
    for variant, (fn, states, _) in SCREENS.items():
        def build(c, s, fn=fn):
            fn(c, s)
        total += matrix(build, variant, OUT, states=states,
                        sizes=((80, 24), (120, 30)), theme=THEME, caps=CAPS,
                        title=f"Instalador Kinder OS · {variant}")
    def toosmall_es(c, st):
        c.center(c.rect, lines=[
            ("Instalador de Kinder OS", "fg.title bold"),
            "",
            ("Pantalla demasiado pequeña", "fg.title bold"),
            "",
            ("Anchura 60 · se necesitan 80", "fg.default"),
            ("Altura 20 · se necesitan 24", "fg.default"),
            "",
            ("Amplía la consola o cambia a otra tty.", "fg.faint"),
        ])
        c.keybar(c.rows - 1, [], right=[("q", "salir")], region="keybar")

    matrix(toosmall_es,
           "portada", OUT, states=["toosmall"], sizes=((60, 20),),
           theme=THEME, caps=CAPS, title="Instalador Kinder OS")
    print(f"total: {len(total)} frames + toosmall")


if __name__ == "__main__":
    main()
