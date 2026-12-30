package com.orchedule.standings.application;

import com.orchedule.standings.domain.Forfeit;
import com.orchedule.standings.domain.GameContext;
import com.orchedule.standings.domain.GameResult;
import com.orchedule.standings.domain.GameResultRepository;
import com.orchedule.standings.domain.PartScore;
import com.orchedule.standings.domain.SportProfile;
import com.orchedule.standings.domain.SportProfileRepository;
import com.orchedule.standings.domain.StoredResult;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.http.HttpStatus;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.security.core.Authentication;
import org.springframework.security.core.context.SecurityContextHolder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import org.springframework.web.server.ResponseStatusException;

import java.time.Clock;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

/**
 * Registers, corrects and removes the result of a game. A result is accepted only for a confirmed game that has
 * already started, and it is read with the format of the sport profile of the competition.
 */
@Service
public class GameResultService {

    /** What the organizer enters. The scores may be left out when they follow from the sets. */
    public record Command(Integer homeScore, Integer awayScore, Forfeit forfeit, List<PartScore> parts) {
    }

    private final GameResultRepository results;
    private final SportProfileRepository profiles;
    private final Clock clock;

    @Autowired
    public GameResultService(GameResultRepository results, SportProfileRepository profiles) {
        this(results, profiles, Clock.systemUTC());
    }

    GameResultService(GameResultRepository results, SportProfileRepository profiles, Clock clock) {
        this.results = results;
        this.profiles = profiles;
        this.clock = clock;
    }

    @PreAuthorize("isAuthenticated()")
    @Transactional(readOnly = true)
    public Optional<StoredResult> get(UUID gameId) {
        game(gameId);
        return results.find(gameId);
    }

    @PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
    @Transactional
    public StoredResult record(UUID gameId, Command command) {
        GameResult result = build(gameId, command);
        if (results.find(gameId).isPresent()) {
            throw conflict("El partido ya tiene resultado. Corrígelo en lugar de registrarlo otra vez.");
        }
        results.insert(gameId, result, actor());
        return results.find(gameId).orElseThrow();
    }

    @PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
    @Transactional
    public StoredResult correct(UUID gameId, long expectedVersion, Command command) {
        GameResult result = build(gameId, command);
        if (results.find(gameId).isEmpty()) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "El partido todavía no tiene resultado.");
        }
        if (!results.update(gameId, result, expectedVersion, actor())) {
            throw conflict("El resultado ha cambiado. Actualiza antes de corregirlo.");
        }
        return results.find(gameId).orElseThrow();
    }

    @PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
    @Transactional
    public void remove(UUID gameId, long expectedVersion) {
        game(gameId);
        if (results.find(gameId).isEmpty()) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "El partido no tiene resultado.");
        }
        if (!results.delete(gameId, expectedVersion)) {
            throw conflict("El resultado ha cambiado. Actualiza antes de eliminarlo.");
        }
    }

    private GameResult build(UUID gameId, Command command) {
        GameContext game = game(gameId);
        if (!game.confirmed()) {
            throw conflict("Solo se registran resultados de partidos confirmados.");
        }
        if (game.scheduledAt() == null || game.scheduledAt().isAfter(clock.instant())) {
            throw conflict("El partido todavía no se ha jugado.");
        }
        SportProfile profile = profiles.findForCompetition(game.competitionId()).orElseThrow(() -> conflict(
                "La competición no tiene perfil de deporte. Asígnale uno antes de registrar resultados."));
        try {
            return profile.format().build(game.homeTeamId(), game.awayTeamId(), command.homeScore(),
                    command.awayScore(), command.forfeit(), command.parts(), profile.rules().allowDraws());
        } catch (IllegalArgumentException e) {
            throw new ResponseStatusException(HttpStatus.BAD_REQUEST, e.getMessage());
        }
    }

    private GameContext game(UUID gameId) {
        return results.findGame(gameId)
                .orElseThrow(() -> new ResponseStatusException(HttpStatus.NOT_FOUND, "El partido no existe."));
    }

    private static String actor() {
        Authentication authentication = SecurityContextHolder.getContext().getAuthentication();
        return authentication == null ? "system" : authentication.getName();
    }

    private static ResponseStatusException conflict(String message) {
        return new ResponseStatusException(HttpStatus.CONFLICT, message);
    }
}
