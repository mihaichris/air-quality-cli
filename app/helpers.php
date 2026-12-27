<?php

declare(strict_types=1);

use Minicli\Config;
use Minicli\Input;

/**
 * @return array<string, mixed[]>
 */
function config_default(string $configDir): array
{
    $config = [];

    /** @var array<string, mixed[]> $pathnames */
    $pathnames = glob($configDir . '/*.php');
    foreach ($pathnames as $pathname) {
        $configData = include $pathname;
        if (is_array($configData)) {
            $config = array_merge($config, $configData);
        }
    }

    return $config;
}

function input(string $prompt = 'Input Value:'): \Minicli\Input
{
    return new Input($prompt);
}

/**
 * Lets the tests answer the requests to Open-Meteo without a network.
 */
function http_handler(Config $config): ?callable
{
    $handler = $config->__get('http_handler');

    return is_callable($handler) ? $handler : null;
}
