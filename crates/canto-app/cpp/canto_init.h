#pragma once

#include <QString>

// Where this library lives. Everything that is kept between two starts belongs below it.
QString canto_data_folder();

#ifdef _WIN32
void canto_windows_start(); // before the application exists
void canto_windows_ready(); // after it
#endif

extern "C" {
void canto_pre_init();
void canto_post_app_init();
}
