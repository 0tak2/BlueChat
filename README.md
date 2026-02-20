# BlueChat

- CoreBluetooth를 이용한 BLE 근거리 채팅 예제

## Background

- BLE (Bluetooth Low Energy)는 Bluetooth 4.0 스펙에 포함되기 시작한 새로운 전송 기술
- BR/EDR 방식을 사용했던 이전의 전송 기술은 Classic Bluetooth라고 불러 구분함
- CoreBluetooth는 Apple의 Bluetooth 스펙에 대한 소프트웨어 구현이자, Bluetooth LE/BR/EDR 기능을 Apple 디바이스에서 제공하는 프레임워크

## Essentials

- CoreBluetooth는 GATT(Generic Attribute Profile, Bluetooth 스펙에서의 로우 레벨 데이터 구조)를 객체지향 스타일로 구현하고 있음. 접두사 CB
- 공통 타입
  - CBService: 주변 기기(peripherals, CB의 CBPeripherals)에서 제공하는 서비스를 표현하는 타입. (ex> TemperatureService)
  - CBCharacteristic: 서비스에서 제공하는 특정한 값, 데이터를 표현하는 타입. (ex> currentTempCharacteristic, currentBatteryCharacteristic)
- Central 기기에서 사용하는 타입들
  - CBCentralManager: 주변 기기를 찾고, 연결하고, 관리하는 매니저 객체. Delegate를 통해 Bluetooth 연결 사이클에 맞는 필요 작업을 수행할 수 있음.
  - CBPeripheral: 주변 기기를 표현하는 타입 (Central 기기 입장에서는 자신의 상대 기기)
- Peripheral 기기에서 사용하는 타입들
  - CBPeripheralManager: 사용 가능한 주변기기 서비스(GATT에서의 Service)를 Central 기기에 Advertise하는 등 주변 기기 관리를 수행하는 매니저 객체. Delegate 지정 가능.
  - CBCentral: Central 기기를 표현하는 타입 (Peripheral 기기 입장에서는 자신의 상대 기기)

## This app

- Apple 문서의 LE 통신 예제는 UIKit + Storyboard로 짜여져있음
- ViewController에 뷰 코드와 함께 섞여있던 Bluetooth 관련 로직을 분리시킴
- SwiftUI를 통해 렌더링
- 두 기기중 한 대는 Central, 한 대는 Peripheral 선택 필수.
- 하나의 Characteristic을 이용해 양방향 소통하도록 구현함

## Known Issue (to be fixed)

- [ ] Bluetooth 상태 변화에 따른 뷰 업데이트가 잘 안되고 있음
- [ ] 예외처리 보강 필요
- [ ] 평문 메시지를 바로 보내고 있는데, 더 많은 메타데이터를 포함할 필요가 있음. 미리 정의된 구조체를 직렬화해서 보내고 받도록 수정 필요

## Also see

- [Core Bluetooth](https://developer.apple.com/documentation/corebluetooth/)
- [[Sample Code] Transferring Data Between Bluetooth Low Energy Devices](https://developer.apple.com/documentation/corebluetooth/transferring-data-between-bluetooth-low-energy-devices)
- [BLE Software Model](https://en.wikipedia.org/wiki/Bluetooth_Low_Energy#Software_model)
- [GATT](https://www.bluetooth.com/wp-content/uploads/Files/Specification/HTML/Core-54/out/en/host/generic-attribute-profile--gatt-.html)
