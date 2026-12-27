<?php

use App\Theme\GreenTheme;
use Minicli\Output\CLIColors;

test('the green theme colours', function () {
    expect((new GreenTheme())->getThemeColors())->toBe([
        'default' => [CLIColors::$FG_GREEN],
        'alt' => [CLIColors::$FG_BLACK, CLIColors::$BG_GREEN],
        'info' => [CLIColors::$FG_WHITE],
        'info_alt' => [CLIColors::$FG_WHITE, CLIColors::$BG_GREEN],
    ]);
});
