package com.orchedule.team.domain;

import java.time.LocalTime;

/** Hours a team can rate, one per hour from 09:00 to 22:00. The name is {@code Hhh_mm}, for example {@code H18_00}. */
public enum MatchHour {
    H09_00,
    H10_00,
    H11_00,
    H12_00,
    H13_00,
    H14_00,
    H15_00,
    H16_00,
    H17_00,
    H18_00,
    H19_00,
    H20_00,
    H21_00,
    H22_00;

    public LocalTime toLocalTime() {
        String name = name();
        return LocalTime.of(Integer.parseInt(name.substring(1, 3)), Integer.parseInt(name.substring(4, 6)));
    }
}
