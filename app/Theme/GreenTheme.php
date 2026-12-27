<?php

namespace App\Theme;

use Minicli\Output\Theme\DefaultTheme;
use Minicli\Output\CLIColors;
use Minicli\Output\ThemeStyle;

final class GreenTheme extends DefaultTheme
{
    /**
     * @return array{default: mixed[], alt: mixed[], info: mixed[], info_alt: mixed[]}
     */
    public function getThemeColors(): array
    {
        return [
            'default'     => [CLIColors::$FG_GREEN],
            'alt'         => [CLIColors::$FG_BLACK, CLIColors::$BG_GREEN],
            'info'        => [CLIColors::$FG_WHITE],
            'info_alt'    => [CLIColors::$FG_WHITE, CLIColors::$BG_GREEN]
        ];
    }

    /**
     * Minicli themes accept only a fixed list of styles, so the air quality levels are added here.
     */
    public function getStyle(string $name): ThemeStyle
    {
        return match ($name) {
            'aqi_good' => ThemeStyle::make(CLIColors::$FG_CYAN),
            'aqi_fair' => ThemeStyle::make(CLIColors::$FG_GREEN),
            'aqi_moderate' => ThemeStyle::make(CLIColors::$FG_YELLOW),
            'aqi_poor' => ThemeStyle::make(CLIColors::$FG_RED),
            'aqi_very_poor' => ThemeStyle::make('1;31'),
            'aqi_extremely_poor' => ThemeStyle::make(CLIColors::$FG_MAGENTA),
            default => parent::getStyle($name),
        };
    }
}
