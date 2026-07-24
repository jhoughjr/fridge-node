//===----------------------------------------------------------------------===//
//
// fridge_node bridging header — exposes ESP-IDF C APIs (and this project's
// own C helpers) to the Swift side of the build (Main.swift + FridgeCore).
//
// Modeled on swift-embedded-examples' esp32-led-strip-sdk and esp32-uart-echo
// BridgingHeader.h files: https://github.com/swiftlang/swift-embedded-examples
//
//===----------------------------------------------------------------------===//

#ifndef BRIDGING_HEADER_H
#define BRIDGING_HEADER_H

#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "freertos/FreeRTOS.h"
#include "freertos/task.h"

#include "esp_err.h"
#include "esp_log.h"
#include "nvs_flash.h"
#include "esp_wifi.h"
#include "esp_netif.h"
#include "esp_event.h"
#include "esp_http_server.h"
#include "driver/i2c_master.h"

#include "sdkconfig.h"

#include "wifi_connect.h"
#include "http_server.h"

#include "state_lock.h"

#endif /* BRIDGING_HEADER_H */
