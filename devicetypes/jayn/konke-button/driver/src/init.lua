-- Konke 1-button (3AFE280100510001)
local capabilities = require "st.capabilities"
local ZigbeeDriver = require "st.zigbee"
local clusters = require "st.zigbee.zcl.clusters"
local data_types = require "st.zigbee.data_types"
local device_management = require "st.zigbee.device_management"
local log = require "log"

local OnOff = clusters.OnOff
local Power = clusters.PowerConfiguration

-- The button reports OnOff = 0x80/0x81/0x82 with a Boolean type.
-- The stock Boolean parser turns all of these into "false", so keep the raw byte.
local Boolean = data_types.Boolean
local boolean_mt = getmetatable(Boolean)
Boolean.deserialize = function(buf, field_name)
  local raw = buf:read_u8()
  return setmetatable({ value = (raw == 1), raw = raw, field_name = field_name }, boolean_mt)
end

local EVENTS = {
  [0x80] = capabilities.button.button.pushed,
  [0x81] = capabilities.button.button.double,
  [0x82] = capabilities.button.button.held,
}

local function on_off_handler(driver, device, value, zb_rx)
  local code = value.raw or value.value
  log.info("Konke button code: " .. tostring(code))
  local event = EVENTS[code]
  if event then
    device:emit_event(event({ state_change = true }))
  end
end

-- unit: 100 mV, 2.5 V = 0 %, 3.0 V = 100 %
local function voltage_handler(driver, device, value, zb_rx)
  local pct = math.max(0, math.min(100, (value.value - 25) * 20))
  device:emit_event(capabilities.battery.battery(math.floor(pct)))
end

local function init_button(driver, device)
  device:emit_event(capabilities.button.supportedButtonValues(
    { "pushed", "double", "held" }, { visibility = { displayed = false } }))
  device:emit_event(capabilities.button.numberOfButtons(
    { value = 1 }, { visibility = { displayed = false } }))
end

local function configure(driver, device)
  device:send(device_management.build_bind_request(
    device, Power.ID, driver.environment_info.hub_zigbee_eui))
  device:send(Power.attributes.BatteryVoltage:configure_reporting(device, 3600, 21600, 1))
  device:send(Power.attributes.BatteryVoltage:read(device))
end

local function refresh(driver, device, command)
  device:send(Power.attributes.BatteryVoltage:read(device))
end

local driver = ZigbeeDriver("konke-button", {
  supported_capabilities = { capabilities.button, capabilities.battery, capabilities.refresh },
  zigbee_handlers = {
    attr = {
      [OnOff.ID] = { [OnOff.attributes.OnOff.ID] = on_off_handler },
      [Power.ID] = { [Power.attributes.BatteryVoltage.ID] = voltage_handler },
    },
  },
  capability_handlers = {
    [capabilities.refresh.ID] = { [capabilities.refresh.commands.refresh.NAME] = refresh },
  },
  lifecycle_handlers = {
    added = init_button,
    doConfigure = configure,
    driverSwitched = function(driver, device)
      init_button(driver, device)
      configure(driver, device)
    end,
  },
  health_check = false,
})
driver:run()
