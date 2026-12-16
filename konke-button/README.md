# Konke 1버튼 (Zigbee) SmartThings Edge 드라이버

Konke(KPKEY) 1버튼 Zigbee 리모컨을 SmartThings Edge에서 쓰기 위한 전용 드라이버입니다.
단일 클릭 / 더블 클릭 / 길게 누르기와 배터리 잔량을 지원합니다.

## 지원 기기

| 제조사 | 모델 (Zigbee model ID) | 비고 |
|--------|------------------------|------|
| Konke  | `3AFE280100510001`     | 1버튼 멀티 기능 버튼 |
| Konke  | `3AFE170100510001`     | 위와 동일 계열 |

Konke 기기는 Zigbee 채널 15, 20, 25에서만 안정적으로 동작한다고 알려져 있습니다.
페어링이 불안정하면 허브/코디네이터의 Zigbee 채널을 확인해 보세요.

## 지원 기능

| 동작 | SmartThings 버튼 값 | 기기가 보내는 값 |
|------|---------------------|------------------|
| 한 번 누름 | `pushed` | `0x80` |
| 두 번 누름 | `double` | `0x81` |
| 길게 누름 | `held` | `0x82` |

- 배터리: 전압 기반으로 환산해 `battery` 값으로 표시
- 새로고침(`refresh`): 배터리 전압 다시 읽기

## 동작 방식

이 버튼은 표준 Zigbee 버튼과 달리 OnOff 클러스터의 On/Off/Toggle **명령**을 보내지 않고,
OnOff 클러스터의 `OnOff` **속성 리포트**(Boolean 타입)로 위 값을 보냅니다.

1. **속성 핸들러 사용**: 명령 핸들러가 아니라 `zigbee_handlers.attr[OnOff][OnOff]`에 핸들러를 등록합니다.
2. **Boolean 파서 교체**: 코드 주석 기준으로 기본 Boolean 파서는 `0x80/0x81/0x82`를 모두 `false`로 바꿔 버려서 구분이 안 됩니다.
   그래서 `Boolean.deserialize`를 덮어써서 원본 바이트(`raw`)를 보존하고, 핸들러에서 그 값으로 이벤트를 결정합니다.
3. **버튼 capability 초기화**: `added`와 `driverSwitched`에서 `supportedButtonValues`(`pushed`, `double`, `held`)와
   `numberOfButtons = 1`을 직접 내보냅니다.
4. **배터리**: PowerConfiguration 클러스터의 `BatteryVoltage`를 바인딩하고 리포팅을 설정합니다.
   단위는 100 mV이며 2.5 V = 0 %, 3.0 V = 100 % 로 선형 환산합니다.

## 폴더 구조

```
konke-button/
├── README.md
└── driver/
    ├── config.yml                 # 드라이버 이름, packageKey, 권한
    ├── fingerprints.yml           # 기기 매칭 (제조사/모델)
    ├── profiles/
    │   └── konke-button.yml       # capability: button, battery, refresh
    └── src/
        └── init.lua               # 핸들러 로직
```

## 설치 방법

[SmartThings CLI](https://github.com/SmartThingsCommunity/smartthings-cli)가 필요합니다.

```bash
# 1. 로그인 (처음 한 번)
smartthings login

# 2. 드라이버 패키징 + 채널에 올리기
smartthings edge:drivers:package konke-button/driver

# 3. 채널 만들기 (이미 있으면 생략)
smartthings edge:channels:create

# 4. 드라이버를 채널에 할당
smartthings edge:channels:assign

# 5. 허브를 채널에 등록
smartthings edge:channels:enroll

# 6. 허브에 드라이버 설치
smartthings edge:drivers:install
```

각 명령은 실행하면 대화형으로 채널/드라이버/허브를 고르게 해 줍니다.

## 기기 추가

1. SmartThings 앱에서 **기기 추가 → 주변 기기 검색**을 실행합니다.
2. 버튼의 리셋(페어링) 버튼을 눌러 페어링 모드로 만듭니다.
3. 기기가 `Konke Button`으로 추가되면 정상입니다.
   다른 드라이버(예: 범용 Zigbee 드라이버)로 붙었다면 기기 상세 화면에서 **드라이버 변경**으로 이 드라이버를 선택하세요.

## 문제 해결

- 버튼을 눌러도 아무 반응이 없을 때: 허브 로그에서 `Konke button code:` 줄이 찍히는지 확인합니다.

  ```bash
  smartthings edge:drivers:logcat
  ```

  - 로그가 찍히지 않음 → 드라이버가 이벤트를 받지 못하는 것입니다. 기기가 이 드라이버에 붙어 있는지, Zigbee 채널이 맞는지 확인하세요.
  - 로그는 찍히는데 이벤트가 안 나옴 → 값이 `0x80/0x81/0x82`가 아닐 수 있습니다. 찍힌 값을 확인해 `src/init.lua`의 `EVENTS` 표를 고치세요.
- 앱에서 버튼 동작이 자동화 조건에 안 보일 때: 기기를 한 번 삭제 후 다시 추가해 `supportedButtonValues`가 초기화되게 합니다.
- 배터리 값이 이상할 때: 환산식은 선형 근사입니다. 필요하면 `voltage_handler`의 계수를 조정하세요.

## 참고

- 기존에 범용 Tuya 버튼류 드라이버로는 이 기기가 동작하지 않았고, 이 전용 드라이버로 정상 동작하는 것을 확인했습니다.
- Konke 버튼의 Zigbee ID와 지원 동작은 [Blakadder Zigbee 데이터베이스](https://zigbee.blakadder.com/Konke_KPKEY.html)에도 정리되어 있습니다.

테스트테스트
