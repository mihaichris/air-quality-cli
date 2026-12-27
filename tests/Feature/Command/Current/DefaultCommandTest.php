<?php

use App\Command\Current\DefaultController;

test('execute without latitude params will throw exception', function () {
    app()->runCommand(['air-quality', 'current', 'longitude=26.14']);
})->expectExceptionMessage('Latitude param not provided.');

test('execute without longitude params will throw exception', function () {
    app()->runCommand(['air-quality', 'current', 'latitude=44.38']);
})->expectExceptionMessage('Longitute param not provided.');

test('execute without all params will throw exception', function () {
    app()->runCommand(['air-quality', 'current']);
})->expectException(InvalidArgumentException::class);

test('execute with params will not ask for prompts', function () {
    app()->runCommand(['air-quality', 'current', 'latitude=44.38', 'longitude=26.14']);
})->expectNotToPerformAssertions();

test('execute with params and not filter will return table with all weather variables', function () {
    app()->runCommand(['air-quality', 'current', 'variables=ozone', 'latitude=44.38', 'longitude=26.14']);
    $weatherVariables = ['Particulate Matter (PM10)', 'Particulate Matter (PM2.5)', 'Carbon Monoxide', 'Nitrogen Dioxide', 'Sulphur Dioxide', 'Aerosol Optical Depth', 'Dust', 'UV Index', 'UV Index Clear Sky', 'Ammonia', 'Alder Pollen', 'Birch Pollen', 'Grass Pollen', 'Mugwort Pollen', 'Olive Pollen', 'Ragweed Pollen'];
    foreach ($weatherVariables as $expectedWeatherVariable) {
        $this->assertStringNotContainsString($expectedWeatherVariable, $this->getActualOutputForAssertion());
    }
});

test('execute with params and filtered by non valid weather variable will throw exception', function () {
    /** @var TestCase $this */
    app()->runCommand(['air-quality', 'current', 'variables=test', 'latitude=44.38', 'longitude=26.14']);
})->expectException(InvalidArgumentException::class);

test('execute with non valid weather variables will name them', function () {
    app()->runCommand(['air-quality', 'current', 'variables=ozone,foo,bar', 'latitude=44.38', 'longitude=26.14']);
})->throws(InvalidArgumentException::class, 'Input weather variables are not valid: foo,bar');

test('execute will return each value with its unit', function () {
    app(['ozone' => 71.5, 'dust' => null])->runCommand(['air-quality', 'current', 'variables=ozone,dust', 'latitude=44.38', 'longitude=26.14']);
    expect(plainOutput($this->getActualOutputForAssertion()))->toBe("Ozone: 71.5 μg/m³\nDust: NA μg/m³");
});

test('execute will set the air quality index apart', function (?float $index, string $expected) {
    app(['ozone' => 71.5, 'european_aqi' => $index])->runCommand(['air-quality', 'current', 'variables=ozone,european_aqi', 'latitude=44.38', 'longitude=26.14']);
    expect(plainOutput($this->getActualOutputForAssertion()))->toBe("Ozone: 71.5 μg/m³\n\nEuropean Air Quality Index (AQI): {$expected} EAQI");
})->with([
    'with a value' => [42.0, '42'],
    'without a value' => [null, 'NA'],
]);

test('the colour of a low air quality index', function (?float $index, string $colour) {
    expect((new DefaultController())->getColourBasedOnWeatherValue($index))->toBe($colour);
})->with([[null, 'blue'], [9.5, 'blue'], [10.0, 'green']]);
