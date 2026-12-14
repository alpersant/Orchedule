package com.orchedule.shared.csv;

import org.junit.jupiter.api.Test;

import java.nio.charset.StandardCharsets;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class SingleColumnCsvReaderTest {
    private final SingleColumnCsvReader reader = new SingleColumnCsvReader("name", 1024, 3, 20);

    private byte[] csv(String text) {
        return text.getBytes(StandardCharsets.UTF_8);
    }

    @Test
    void readsValuesWithBomAndMixedLineEndings() {
        assertThat(reader.read(csv("\uFEFFname\r\n A \rB\n"))).containsExactly("A", "B");
    }

    @Test
    void supportsQuotedValues() {
        assertThat(reader.read(csv("name\n\"A, B\"\n\"C \"\"D\"\"\"\n"))).containsExactly("A, B", "C \"D\"");
    }

    @Test
    void rejectsWrongHeaderExtraColumnsAndUnclosedQuotes() {
        assertThatThrownBy(() -> reader.read(csv("nombre\nA\n"))).isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> reader.read(csv("name\nA,B\n"))).isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> reader.read(csv("name\n\"A\n"))).isInstanceOf(IllegalArgumentException.class);
    }

    @Test
    void enforcesRowLineAndByteLimits() {
        assertThatThrownBy(() -> reader.read(csv("name\nA\nB\nC\nD\n"))).isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> reader.read(csv("name\n" + "A".repeat(21) + "\n")))
                .isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> reader.read(new byte[1025])).isInstanceOf(IllegalArgumentException.class);
    }

    @Test
    void rejectsInvalidUtf8AndHeaderOnlyFiles() {
        assertThatThrownBy(() -> reader.read(new byte[] {(byte) 0xff})).isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> reader.read(csv("name\n"))).isInstanceOf(IllegalArgumentException.class);
    }
}
