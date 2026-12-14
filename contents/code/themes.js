.pragma library

var THEMES = {
    "midnight": {
        label: "Midnight (Default)",
        bg: "#14161f",
        card: "#1b1e2b",
        border: "#2a2f42",
        text: "#eef1f8",
        muted: "#8e96ad",
        track: "#25293a",
        accent: "#38bdf8",
        codexAccent: "#40916c"
    },
    "system": {
        label: "System Theme",
        bg: null,
        card: null,
        border: null,
        text: null,
        muted: null,
        track: null,
        accent: null,
        codexAccent: "#40916c"
    },
    "catppuccin": {
        label: "Catppuccin Mocha",
        bg: "#1e1e2e",
        card: "#252538",
        border: "#3b3e57",
        text: "#cdd6f4",
        muted: "#a6adc8",
        track: "#313244",
        accent: "#89b4fa",
        codexAccent: "#a6e3a1"
    },
    "nord": {
        label: "Nord",
        bg: "#242933",
        card: "#2e3440",
        border: "#434c5e",
        text: "#eceff4",
        muted: "#9aa5b8",
        track: "#3b4252",
        accent: "#88c0d0",
        codexAccent: "#a3be8c"
    },
    "tokyo": {
        label: "Tokyo Night",
        bg: "#16161e",
        card: "#1a1b26",
        border: "#2f3549",
        text: "#c0caf5",
        muted: "#787c99",
        track: "#24283b",
        accent: "#7aa2f7",
        codexAccent: "#9ece6a"
    },
    "dracula": {
        label: "Dracula",
        bg: "#1e1f29",
        card: "#282a36",
        border: "#44475a",
        text: "#f8f8f2",
        muted: "#9aa0be",
        track: "#343746",
        accent: "#bd93f9",
        codexAccent: "#50fa7b"
    },
    "gruvbox": {
        label: "Gruvbox Dark",
        bg: "#1d2021",
        card: "#282828",
        border: "#504945",
        text: "#ebdbb2",
        muted: "#a89984",
        track: "#3c3836",
        accent: "#83a598",
        codexAccent: "#b8bb26"
    },
    "light": {
        label: "Light",
        bg: "#f5f7fb",
        card: "#ffffff",
        border: "#d8dee9",
        text: "#1e293b",
        muted: "#64748b",
        track: "#e2e8f0",
        accent: "#2563eb",
        codexAccent: "#16a34a"
    }
};

function getTheme(key) {
    return THEMES[key] || THEMES["midnight"];
}

function themeKeys() {
    return ["midnight", "system", "catppuccin", "nord", "tokyo", "dracula", "gruvbox", "light"];
}
