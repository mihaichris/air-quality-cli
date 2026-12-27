<?php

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

test('execute will colour the air quality index by its European level', function (?float $index, string $colour) {
    app(['european_aqi' => $index])->runCommand(['air-quality', 'current', 'variables=european_aqi', 'latitude=44.38', 'longitude=26.14']);
    expect($this->getActualOutputForAssertion())->toContain("\e[{$colour}mEuropean Air Quality Index (AQI): ");
})->with([
    'unknown' => [null, '1;37'],
    'good' => [0.0, '0;36'],
    'still good' => [19.0, '0;36'],
    'fair' => [20.0, '0;32'],
    'still fair' => [39.0, '0;32'],
    'moderate' => [40.0, '0;33'],
    'still moderate' => [59.0, '0;33'],
    'poor' => [60.0, '0;31'],
    'still poor' => [79.0, '0;31'],
    'very poor' => [80.0, '1;31'],
    'still very poor' => [100.0, '1;31'],
    'extremely poor' => [101.0, '0;35'],
]);
