.pragma library

var THEMES = {
    colorful: {
        label: "Vivid Gradient (Time Pulse)",
        bg: null,
        text: null,
        border: null,
        track: null,
        bars: [
            ["#38BDF8", "#3B82F6"],
            ["#34D399", "#10B981"],
            ["#FBBF24", "#F97316"],
            ["#C084FC", "#EC4899"],
            ["#FB7185", "#F43F5E"]
        ]
    },
    system: {
        label: "System Accent",
        bg: null,
        text: null,
        border: null,
        track: null,
        bars: null
    },
    monochrome: {
        label: "Monochrome",
        bg: null,
        text: null,
        border: null,
        track: null,
        monochrome: true,
        bars: null
    },
    catppuccin: {
        label: "Catppuccin Mocha",
        bg: "#1E1E2E",
        text: "#CDD6F4",
        border: "#45475A",
        track: "#313244",
        bars: [
            ["#74C7EC", "#89B4FA"],
            ["#A6E3A1", "#94E2D5"],
            ["#F9E2AF", "#FAB387"],
            ["#CBA6F7", "#F5C2E7"],
            ["#F38BA8", "#EBA0AC"]
        ]
    },
    nord: {
        label: "Nord",
        bg: "#2E3440",
        text: "#ECEFF4",
        border: "#4C566A",
        track: "#3B4252",
        bars: [
            ["#8FBCBB", "#88C0D0"],
            ["#A3BE8C", "#8FBCBB"],
            ["#EBCB8B", "#D08770"],
            ["#B48EAD", "#BF616A"],
            ["#BF616A", "#D08770"]
        ]
    },
    tokyonight: {
        label: "Tokyo Night",
        bg: "#1A1B26",
        text: "#C0CAF5",
        border: "#414868",
        track: "#292E42",
        bars: [
            ["#7DCFFF", "#7AA2F7"],
            ["#73DACA", "#9ECE6A"],
            ["#E0AF68", "#FF9E64"],
            ["#BB9AF7", "#F7768E"],
            ["#F7768E", "#FF9E64"]
        ]
    },
    dracula: {
        label: "Dracula",
        bg: "#282A36",
        text: "#F8F8F2",
        border: "#6272A4",
        track: "#44475A",
        bars: [
            ["#8BE9FD", "#62B6F5"],
            ["#50FA7B", "#3CE09B"],
            ["#F1FA8C", "#FFB86C"],
            ["#BD93F9", "#FF79C6"],
            ["#FF5555", "#FF79C6"]
        ]
    },
    gruvbox: {
        label: "Gruvbox Dark",
        bg: "#282828",
        text: "#EBDBB2",
        border: "#504945",
        track: "#3C3836",
        bars: [
            ["#8EC07C", "#83A598"],
            ["#B8BB26", "#98971A"],
            ["#FABD2F", "#FE8019"],
            ["#D3869B", "#FB4934"],
            ["#FB4934", "#CC241D"]
        ]
    },
    rosepine: {
        label: "Rosé Pine",
        bg: "#191724",
        text: "#E0DEF4",
        border: "#403D52",
        track: "#26233A",
        bars: [
            ["#9CCFD8", "#31748F"],
            ["#9CCFD8", "#C4A7E7"],
            ["#F6C177", "#EA9A97"],
            ["#C4A7E7", "#EB6F92"],
            ["#EB6F92", "#EA9A97"]
        ]
    }
};

function getTheme(mode) {
    return THEMES[mode] || THEMES.colorful;
}

function themeKeys() {
    return [
        "colorful",
        "system",
        "monochrome",
        "catppuccin",
        "nord",
        "tokyonight",
        "dracula",
        "gruvbox",
        "rosepine"
    ];
}
