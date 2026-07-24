//===----------------------------------------------------------------------===//
// Shared-state lock for the Swift globals in Main.swift (`current`/`history`),
// written by the sensor loop on the main task and read by fridge_api_json()
// on an ESP-IDF httpd worker task.
//
// This is a FreeRTOS mutex, NOT a portMUX critical section: the writer calls
// History.append while holding the lock, which can heap-allocate (array
// growth, and copy-on-write when a reader snapshot shares storage) — and
// allocating with interrupts masked inside taskENTER_CRITICAL is exactly the
// kind of thing that asserts in ESP-IDF. A mutex allows allocation and
// arbitrary work while held; both parties are ordinary tasks, so blocking is
// fine.
//===----------------------------------------------------------------------===//

#ifndef STATE_LOCK_H
#define STATE_LOCK_H

/// Must be called once, before the HTTP server starts and before the first
/// fridge_state_lock() — app_main does this first thing.
void fridge_state_lock_init(void);
void fridge_state_lock(void);
void fridge_state_unlock(void);

#endif /* STATE_LOCK_H */
