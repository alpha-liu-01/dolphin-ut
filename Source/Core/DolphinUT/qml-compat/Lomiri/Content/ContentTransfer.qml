// Copyright 2026 Dolphin Emulator Project
// SPDX-License-Identifier: GPL-2.0-or-later

import QtQuick

// Lomiri.Content's ContentTransfer (stand-in): its enums only.
QtObject {
    enum State { Created, Initiated, InProgress, Charged, Collected, Aborted, Finalized, Downloading, Downloaded }
    enum SelectionType { Single, Multiple }
}
