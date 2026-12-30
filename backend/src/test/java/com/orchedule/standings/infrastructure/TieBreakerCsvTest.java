package com.orchedule.standings.infrastructure;

import com.orchedule.standings.domain.TieBreaker;
import org.junit.jupiter.api.Test;

import java.util.List;

import static org.assertj.core.api.Assertions.assertThat;
import static org.assertj.core.api.Assertions.assertThatThrownBy;

class TieBreakerCsvTest {

    @Test
    void keepsTheOrderWhenWritingAndReading() {
        List<TieBreaker> breakers = List.of(TieBreaker.HEAD_TO_HEAD_POINTS, TieBreaker.SCORE_DIFFERENCE, TieBreaker.WINS);

        String text = TieBreakerCsv.format(breakers);

        assertThat(text).isEqualTo("HEAD_TO_HEAD_POINTS,SCORE_DIFFERENCE,WINS");
        assertThat(TieBreakerCsv.parse(text)).containsExactlyElementsOf(breakers);
    }

    @Test
    void anEmptyTextMeansNoCriteriaAndAnUnknownNameIsRejected() {
        assertThat(TieBreakerCsv.parse("")).isEmpty();
        assertThat(TieBreakerCsv.parse(null)).isEmpty();
        assertThatThrownBy(() -> TieBreakerCsv.parse("WINS,CARDS"))
                .isInstanceOf(IllegalArgumentException.class)
                .hasMessageContaining("CARDS");
    }
}
