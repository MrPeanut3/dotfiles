import QtQuick
import qs

// Keyboard layout, typing, mouse and touchpad. The values shown are Hyprland's own.
Page {
    id: page
    title: "Mouse & keyboard"
    hint: "Layout, speed and scrolling"
    readonly property var names: ["input:kb_layout", "input:numlock_by_default", "input:repeat_rate", "input:repeat_delay", "input:sensitivity", "input:accel_profile", "input:natural_scroll", "input:touchpad:natural_scroll"]
    readonly property var now: {
        const o = {};
        for (const line of opts.out.split("\n")) { try { const v = JSON.parse(line); o[v.option] = v.str ?? v.bool ?? v.int ?? v.float; } catch (e) {} }
        return o;
    }
    function of(name, start) { const v = now["input:" + name]; return v === undefined ? start : v; }
    Read { id: opts; command: ["sh", "-c", "for o in \"$@\"; do hyprctl getoption \"$o\" -j | tr -d '\\n'; echo; done", "sh"].concat(page.names) }
    readonly property var layouts: {
        const l = [["us", "English (US)"], ["gb", "English (UK)"], ["cz", "Czech"], ["sk", "Slovak"], ["de", "German"], ["pl", "Polish"], ["ua", "Ukrainian"], ["fr", "French"], ["es", "Spanish"]];
        const mine = String(of("kb_layout", "us"));
        return l.some(x => x[0] === mine) ? l : [[mine, mine + " (yours)"]].concat(l);
    }

    Group {
        title: "Keyboard"
        Line { title: "Layout"; Choice { key: "layout"; start: page.of("kb_layout", "us"); options: page.layouts } }
        Line { title: "Num Lock on at start"; Toggle { key: "numlock"; start: page.of("numlock_by_default", false) } }
        Line { title: "Repeat speed"; hint: "While a key is held"; Amount { key: "repeat"; start: page.of("repeat_rate", 25); from: 5; to: 80; step: 1; say: v => v + " / s" } }
        Line { title: "Repeat starts after"; Amount { key: "delay"; start: page.of("repeat_delay", 600); from: 150; to: 1000; step: 10; say: v => v + " ms" } }
    }
    Group {
        title: "Mouse"
        Line { title: "Speed"; Amount { key: "speed"; start: page.of("sensitivity", 0); from: -1; to: 1; step: 0.05; say: v => (v > 0 ? "+" : "") + v.toFixed(2) } }
        Line { title: "Acceleration"; hint: "Fast moves go further"; Toggle { key: "accel"; start: page.of("accel_profile", "") !== "flat" } }
        Line { title: "Scroll the other way round"; hint: "The page follows your finger"; Toggle { key: "natural"; start: page.of("natural_scroll", false) } }
    }
    Group {
        title: "Touchpad"
        Line { title: "Scroll the other way round"; Toggle { key: "padNatural"; start: page.of("touchpad:natural_scroll", false) } }
    }
}
