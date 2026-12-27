<?php

/*
|--------------------------------------------------------------------------
| Test Case
|--------------------------------------------------------------------------
|
| The closure you provide to your test functions is always bound to a specific PHPUnit test
| case class. By default, that class is "PHPUnit\Framework\TestCase". Of course, you may
| need to change it using the "uses()" function to bind a different classes or traits.
|
*/

// uses(Tests\TestCase::class)->in('Feature');

/*
|--------------------------------------------------------------------------
| Expectations
|--------------------------------------------------------------------------
|
| When you're writing tests, you often need to check that values meet certain conditions. The
| "expect()" function gives you access to a set of "expectations" methods that you can use
| to assert different things. Of course, you may extend the Expectation API at any time.
|
*/

use GuzzleHttp\Promise\Create;
use GuzzleHttp\Promise\PromiseInterface;
use GuzzleHttp\Psr7\Response;
use Minicli\App;
use Psr\Http\Message\RequestInterface;

expect()->extend('toBeOne', function () {
    return $this->toBe(1);
});

/*
|--------------------------------------------------------------------------
| Functions
|--------------------------------------------------------------------------
|
| While Pest is very powerful out-of-the-box, you may have some testing code specific to your
| project that you don't want to repeat in every file. Here you can also expose helpers as
| global functions to help you to reduce the number of lines of code in your test files.
|
*/

/**
 * @param array<string, float|null> $values Fixed values for some variables, by code.
 */
function app(array $values = []): App
{
    return new App([...config_default(__DIR__ . '/../config'), 'http_handler' => openMeteo($values)]);
}

/**
 * Answers like the Open-Meteo API: hourly values for the requested days, or from today for 7 days.
 *
 * @param array<string, float|null> $values
 */
function openMeteo(array $values): callable
{
    return function (RequestInterface $request) use ($values): PromiseInterface {
        parse_str($request->getUri()->getQuery(), $query);
        $timezone = new DateTimeZone($query['timezone']);
        $start = new DateTimeImmutable($query['start_date'] ?? 'today', $timezone);
        $end = isset($query['end_date']) ? new DateTimeImmutable($query['end_date'], $timezone) : $start->modify('+6 days');

        $times = [];
        for ($day = $start; $day <= $end; $day = $day->modify('+1 day')) {
            foreach (range(0, 23) as $hour) {
                $times[] = $day->format('Y-m-d') . sprintf('T%02d:00', $hour);
            }
        }

        $hourly = ['time' => $times];
        $units = ['time' => 'iso8601'];
        foreach (explode(',', $query['hourly']) as $position => $code) {
            $hourly[$code] = array_fill(0, count($times), array_key_exists($code, $values) ? $values[$code] : $position + 1.5);
            $units[$code] = $code === 'european_aqi' ? 'EAQI' : 'μg/m³';
        }

        return Create::promiseFor(new Response(200, [], json_encode(['hourly' => $hourly, 'hourly_units' => $units], JSON_THROW_ON_ERROR)));
    };
}

/** The printed text without colours and with single spaces, so that table padding does not matter. */
function plainOutput(string $output): string
{
    return trim((string) preg_replace(['/\e\[[\d;]*m/', '/ {2,}/', '/ +\n/'], ['', ' ', "\n"], $output));
}
