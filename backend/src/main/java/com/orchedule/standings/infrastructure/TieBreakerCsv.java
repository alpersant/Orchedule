package com.orchedule.standings.infrastructure;

import com.orchedule.standings.domain.TieBreaker;

import java.util.ArrayList;
import java.util.List;
import java.util.stream.Collectors;

/** The ordered tie-breakers are stored in one text column: "HEAD_TO_HEAD_POINTS,SCORE_DIFFERENCE". */
final class TieBreakerCsv {

    private TieBreakerCsv() {
    }

    static String format(List<TieBreaker> breakers) {
        return breakers.stream().map(Enum::name).collect(Collectors.joining(","));
    }

    static List<TieBreaker> parse(String text) {
        List<TieBreaker> result = new ArrayList<>();
        if (text == null || text.isBlank()) {
            return result;
        }
        for (String token : text.split(",")) {
            if (token.isBlank()) {
                continue;
            }
            try {
                result.add(TieBreaker.valueOf(token.trim()));
            } catch (IllegalArgumentException e) {
                throw new IllegalArgumentException("Criterio de desempate no válido: " + token.trim());
            }
        }
        return result;
    }
}
