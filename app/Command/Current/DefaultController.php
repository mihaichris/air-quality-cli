<?php

declare(strict_types=1);

namespace App\Command\Current;

use Air\Quality\AirQuality;
use InvalidArgumentException;
use Minicli\Command\CommandController;

final class DefaultController extends CommandController
{
    public function handle(): void
    {
        if (!$this->hasParam('latitude')) {
            throw new InvalidArgumentException('Latitude param not provided.');
        }

        if (!$this->hasParam('longitude')) {
            throw new InvalidArgumentException('Longitute param not provided.');
        }

        $airQuality = new AirQuality((float)$this->getParam('latitude'), (float)$this->getParam('longitude'), http_handler($this->config));
        if ($this->hasParam('variables')) {
            $weatherVariables = explode(',', (string)$this->getParam('variables'));
            $availableWeatherVariables =  array_keys($airQuality->getWeatherVariables());
            $invalidWeatherVariables = array_filter($weatherVariables, static fn (string $weatherVariable): bool => !in_array($weatherVariable, $availableWeatherVariables));
            if ($invalidWeatherVariables !== []) {
                throw new InvalidArgumentException('Input weather variables are not valid: ' . implode(',', $invalidWeatherVariables));
            }
        }

        $airQualityResponse = $airQuality->setTimezone('Europe/Bucharest');
        if (!empty($weatherVariables)) {
            $airQuality->with($weatherVariables);
        }

        $airQualityResponse = $airQuality->getNow();
        foreach ($airQualityResponse->hourly as $values) {
            foreach ($values as $weatherVariable => $value) {
                $unit = $airQualityResponse->units[$weatherVariable];
                if ($weatherVariable === 'European Air Quality Index (AQI)') {
                    $style = $this->getAirQualityStyle($value);
                    $this->newline();
                    $this->out($weatherVariable . ': ' . ($value ?? 'NA') . ' ' . $unit, $style);
                } else {
                    $this->out($weatherVariable . ': ' . ($value ?? 'NA') . ' ' . $unit);
                }

                $this->newline();
            }
        }
    }

    /**
     * The levels of the European Air Quality Index, as given by Open-Meteo.
     */
    private function getAirQualityStyle(?float $index): string
    {
        return match (true) {
            $index === null => 'info',
            $index < 20 => 'aqi_good',
            $index < 40 => 'aqi_fair',
            $index < 60 => 'aqi_moderate',
            $index < 80 => 'aqi_poor',
            $index <= 100 => 'aqi_very_poor',
            default => 'aqi_extremely_poor',
        };
    }
}
