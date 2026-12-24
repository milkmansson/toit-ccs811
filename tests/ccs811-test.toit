// Copyright (C) 2026 Toit contributors.
// Use of this source code is governed by an MIT-style license that can be
// found in the package's LICENSE file.

/**
Tests the driver with a simulated sensor.
Runs on the host.
*/

import expect show *
import serial

import ..src.ccs811

class FakeRegisters extends serial.Registers:
  static STATUS_ ::= 0x00
  static MEAS-MODE_ ::= 0x01
  static ALG-RESULT-DATA_ ::= 0x02
  static BASELINE_ ::= 0x11
  static HW-ID_ ::= 0x20

  values/Map := {
    STATUS_: #[0b1001_1000],  // App mode, valid app, data ready.
    MEAS-MODE_: #[0],
    // 1025 ppm, 7 ppb, no error, current 5 and ADC value 0x123.
    ALG-RESULT-DATA_: #[0x04, 0x01, 0x00, 0x07, 0x98, 0x00, 0x15, 0x23],
    BASELINE_: #[0, 0],
    HW-ID_: #[0x81],
  }

  read-bytes register/int count/int -> ByteArray:
    return values[register][..count].copy

  read-bytes register/int count/int [failure] -> ByteArray:
    return read-bytes register count

  write-bytes register/int data/ByteArray -> none:
    values[register] = data.copy

class FakeDevice implements serial.Device:
  registers/FakeRegisters ::= FakeRegisters
  read amount/int -> ByteArray: unreachable
  write bytes/ByteArray -> none: unreachable

main:
  test-samples
  test-idle
  test-raw-mode
  test-thresholds

test-samples:
  [Ccs811.MODE-1, Ccs811.MODE-2, Ccs811.MODE-3].do: | mode/int |
    driver := Ccs811 FakeDevice --measure-mode=mode
    expect-equals 1025 driver.read-eco2
    expect-equals 7 driver.read-etvoc

test-idle:
  driver := Ccs811 FakeDevice --measure-mode=Ccs811.MODE-0
  expect-null driver.read-eco2
  expect-null (driver.read-etvoc --wait)
  expect-null driver.read-raw-current
  // The sensor can be started later.
  driver.set-measure-mode Ccs811.MODE-1
  expect-equals 1025 driver.read-eco2

/** In mode 4 the sensor only provides the raw values. */
test-raw-mode:
  driver := Ccs811 FakeDevice --measure-mode=Ccs811.MODE-4
  expect-null driver.read-eco2
  expect-null driver.read-etvoc
  expect-equals 5e-6 driver.read-raw-current

test-thresholds:
  device := FakeDevice
  driver := Ccs811 device
  driver.set-eco2-thresholds --low-med=1000
  expect-equals #[0x03, 0xe8, 0x09, 0xc4] device.registers.values[0x10]
  driver.set-eco2-thresholds --med-high=2000
  expect-equals #[0x03, 0xe8, 0x07, 0xd0] device.registers.values[0x10]
