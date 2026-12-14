package com.orchedule.team.application.csv;

import org.junit.jupiter.api.Test;
import java.nio.charset.StandardCharsets;
import static org.assertj.core.api.Assertions.*;

class TeamCsvReaderTest {
    private final TeamCsvReader reader = new TeamCsvReader();
    private byte[] csv(String text) { return text.getBytes(StandardCharsets.UTF_8); }

    @Test void readsNamesAndBom() {
        assertThat(reader.read(csv("\uFEFFname\r\n Norte \r\nSur\r\n"))).containsExactly("Norte", "Sur");
    }
    @Test void supportsQuotedCommaAndEscapedQuotes() {
        assertThat(reader.read(csv("name\n\"Club, Norte\"\n\"Club \"\"Sur\"\"\"\n")))
                .containsExactly("Club, Norte", "Club \"Sur\"");
    }
    @Test void rejectsExtraColumns() {
        assertThatThrownBy(() -> reader.read(csv("name\nA,B\n"))).isInstanceOf(IllegalArgumentException.class);
    }
    @Test void rejectsBadHeader() {
        assertThatThrownBy(() -> reader.read(csv("nombre\nA\n"))).isInstanceOf(IllegalArgumentException.class);
    }
    @Test void rejectsInvalidUtf8() {
        assertThatThrownBy(() -> reader.read(new byte[]{(byte) 0xff})).isInstanceOf(IllegalArgumentException.class);
    }
    @Test void rejectsTooManyRows() {
        assertThatThrownBy(() -> reader.read(csv("name\n" + "A\n".repeat(501))))
                .isInstanceOf(IllegalArgumentException.class);
    }
    @Test void rejectsOversizeInput() {
        assertThatThrownBy(() -> reader.read(new byte[TeamCsvReader.MAX_BYTES + 1]))
                .isInstanceOf(IllegalArgumentException.class);
    }
}
