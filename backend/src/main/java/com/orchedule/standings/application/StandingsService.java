package com.orchedule.standings.application;

import com.orchedule.standings.domain.SportProfile;
import com.orchedule.standings.domain.SportProfileRepository;
import com.orchedule.standings.domain.Standing;
import com.orchedule.standings.domain.StandingsCalculator;
import com.orchedule.standings.domain.StandingsDataRepository;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Isolation;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.util.List;
import java.util.UUID;

/** Builds the table of a season. It only reads: the same results always give the same table. */
@Service
public class StandingsService {

    public record StandingsView(UUID seasonId, UUID competitionId, SportProfile profile, List<Standing> rows,
                                int gamesTotal, int gamesWithResult) {
    }

    private final StandingsDataRepository data;
    private final SportProfileRepository profiles;

    public StandingsService(StandingsDataRepository data, SportProfileRepository profiles) {
        this.data = data;
        this.profiles = profiles;
    }

    @PreAuthorize("isAuthenticated()")
    @Transactional(readOnly = true, isolation = Isolation.REPEATABLE_READ, timeout = 5)
    public StandingsView read(UUID seasonId) {
        UUID competitionId = data.competitionOf(seasonId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "La temporada no existe."));
        SportProfile profile = profiles.findForCompetition(competitionId).orElseThrow(() -> conflict(
                "La competición no tiene perfil de deporte. Asígnale uno para ver la clasificación."));

        List<Standing> rows;
        try {
            rows = StandingsCalculator.calculate(profile.rules(), data.participants(seasonId), data.results(seasonId));
        } catch (IllegalArgumentException e) {
            throw conflict("Los resultados no cumplen las reglas de la competición: " + e.getMessage());
        }
        StandingsDataRepository.GameCounts counts = data.counts(seasonId);
        return new StandingsView(seasonId, competitionId, profile, rows, counts.total(), counts.withResult());
    }

    private static ResponseStatusException conflict(String message) {
        return new ResponseStatusException(HttpStatus.CONFLICT, message);
    }
}
