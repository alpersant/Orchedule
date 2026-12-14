package com.orchedule.shared.csv;

import org.junit.jupiter.api.Test;

import java.nio.charset.StandardCharsets;
import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class CsvTableReaderTest {
    private final CsvTableReader reader = new CsvTableReader(List.of("a", "b", "c"), 1024, 3, 40);

    private byte[] csv(String text) {
        return text.getBytes(StandardCharsets.UTF_8);
    }

    @Test
    void readsRowsWithEmptyCellsAndTrailingSeparator() {
        assertThat(reader.read(csv("a,b,c\n1,,3\n4,5,\n")))
                .containsExactly(List.of("1", "", "3"), List.of("4", "5", ""));
    }

    @Test
    void supportsQuotedCellsWithSeparatorsAndEscapedQuotes() {
        assertThat(reader.read(csv("a,b,c\n\"x, y\",\"q\"\"r\",z\n")))
                .containsExactly(List.of("x, y", "q\"r", "z"));
    }

    @Test
    void rejectsWrongColumnCountAndHeader() {
        assertThatThrownBy(() -> reader.read(csv("a,b,c\n1,2\n"))).isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> reader.read(csv("a,b,c\n1,2,3,4\n"))).isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> reader.read(csv("a,b\n1,2\n"))).isInstanceOf(IllegalArgumentException.class);
    }

    @Test
    void rejectsMalformedQuotes() {
        assertThatThrownBy(() -> reader.read(csv("a,b,c\n\"1,2,3\n"))).isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> reader.read(csv("a,b,c\n\"1\"x,2,3\n"))).isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> reader.read(csv("a,b,c\n1\"x,2,3\n"))).isInstanceOf(IllegalArgumentException.class);
    }

    @Test
    void enforcesRowLineAndByteLimits() {
        assertThatThrownBy(() -> reader.read(csv("a,b,c\n1,2,3\n1,2,3\n1,2,3\n1,2,3\n")))
                .isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> reader.read(csv("a,b,c\n" + "x".repeat(41) + ",2,3\n")))
                .isInstanceOf(IllegalArgumentException.class);
        assertThatThrownBy(() -> reader.read(new byte[1025])).isInstanceOf(IllegalArgumentException.class);
    }
}
