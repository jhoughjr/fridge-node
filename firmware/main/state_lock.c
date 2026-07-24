#include "state_lock.h"

#include "freertos/FreeRTOS.h"
#include "freertos/semphr.h"

// Statically backed so init cannot fail on a fragmented heap.
static StaticSemaphore_t fridge_state_mutex_buf;
static SemaphoreHandle_t fridge_state_mutex;

void fridge_state_lock_init(void) {
    fridge_state_mutex = xSemaphoreCreateMutexStatic(&fridge_state_mutex_buf);
}

void fridge_state_lock(void) {
    xSemaphoreTake(fridge_state_mutex, portMAX_DELAY);
}

void fridge_state_unlock(void) {
    xSemaphoreGive(fridge_state_mutex);
}
