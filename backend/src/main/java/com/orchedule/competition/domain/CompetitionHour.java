package com.orchedule.competition.domain;

public enum CompetitionHour {
    H09("09:00"),
    H10("10:00"),
    H11("11:00"),
    H12("12:00"),
    H13("13:00"),
    H14("14:00"),
    H15("15:00"),
    H16("16:00"),
    H17("17:00"),
    H18("18:00"),
    H19("19:00"),
    H20("20:00"),
    H21("21:00"),
    H22("22:00");

    private final String label;

    CompetitionHour(String label) {
        this.label = label;
    }

    public String getLabel() {
        return label;
    }
}
