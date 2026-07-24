#ifndef FRIDGE_WIFI_CONNECT_H
#define FRIDGE_WIFI_CONNECT_H

#include "esp_err.h"

#ifdef __cplusplus
extern "C" {
#endif

// Brings up WiFi station mode and blocks until an IP address has been
// obtained. On disconnect (auth failure, AP out of range, etc.) it logs and
// retries forever with a fixed 1s backoff — this node has no meaningful
// offline mode (it's a network-only sensor + HTTP server), so "keep trying"
// is the right behavior rather than giving up after N attempts.
//
// `ssid` / `pass` must outlive this call (they are copied into the internal
// wifi_config_t before esp_wifi_start(), not retained beyond that).
esp_err_t fridge_wifi_connect(const char *ssid, const char *pass);

#ifdef __cplusplus
}
#endif

#endif // FRIDGE_WIFI_CONNECT_H
