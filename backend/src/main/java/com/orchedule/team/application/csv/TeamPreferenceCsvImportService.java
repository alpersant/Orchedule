package com.orchedule.team.application.csv;

import com.orchedule.shared.csv.CsvTableReader;
import com.orchedule.team.api.dto.DayPreferenceDto;
import com.orchedule.team.api.dto.SaveTeamPreferenceRequest;
import com.orchedule.team.api.dto.TimePreferenceDto;
import com.orchedule.team.application.SaveTeamPreferenceService;
import com.orchedule.team.application.exception.InvalidTeamPreferenceException;
import com.orchedule.team.application.port.ImportCompetitionPort;
import com.orchedule.team.domain.DayPreference;
import com.orchedule.team.domain.MatchDay;
import com.orchedule.team.domain.MatchHour;
import com.orchedule.team.domain.PreferencePriority;
import com.orchedule.team.domain.RestrictionType;
import com.orchedule.team.domain.Team;
import com.orchedule.team.domain.TeamPreference;
import com.orchedule.team.domain.TeamPreferenceRepository;
import com.orchedule.team.domain.TeamPreferenceValidator;
import com.orchedule.team.domain.TeamRepository;
import com.orchedule.team.domain.TimePreference;
import com.orchedule.shared.csv.CsvNames;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.ArrayList;
import java.util.HashMap;
import java.util.HashSet;
import java.util.LinkedHashMap;
import java.util.List;
import java.util.Locale;
import java.util.Map;
import java.util.Set;
import java.util.UUID;

/**
 * Imports team preferences for one competition from a CSV file.
 * Domain rules are delegated to {@link TeamPreferenceValidator} and {@link SaveTeamPreferenceService}.
 */
@Service
@PreAuthorize("hasAnyRole('ADMIN','ORGANIZER')")
public class TeamPreferenceCsvImportService {
    public static final int MAX_BYTES = 131072;
    public static final int MAX_ROWS = 500;

    private static final List<String> COLUMNS = List.of("team", "restriction_type", "excluded_day",
            "excluded_hour", "days_first", "days_second", "hours_first", "hours_second");
    private static final Map<String, MatchHour> HOURS = hoursByText();

    private final TeamRepository teams;
    private final TeamPreferenceRepository preferences;
    private final SaveTeamPreferenceService save;
    private final ImportCompetitionPort competitions;
    private final CsvTableReader reader = new CsvTableReader(COLUMNS, MAX_BYTES, MAX_ROWS, 512);

    public TeamPreferenceCsvImportService(TeamRepository teams, TeamPreferenceRepository preferences,
            SaveTeamPreferenceService save, ImportCompetitionPort competitions) {
        this.teams = teams;
        this.preferences = preferences;
        this.save = save;
        this.competitions = competitions;
    }

    public record Row(int line, String team, boolean replacing, List<String> errors) {
        public Row {
            errors = List.copyOf(errors);
        }
    }

    public record Preview(String sha256, int count, boolean valid, boolean replaceExisting, List<Row> rows) {
        public Preview {
            rows = List.copyOf(rows);
        }
    }

    public record Result(int created, int replaced) { }

    private record Parsed(UUID teamId, SaveTeamPreferenceRequest request, boolean replacing) { }

    private record Evaluation(Preview preview, List<Parsed> parsed) { }

    @Transactional(readOnly = true)
    public Preview preview(UUID competitionId, byte[] content, boolean replaceExisting) {
        if (!competitions.isOpen(competitionId)) {
            throw notAvailable();
        }
        return evaluate(competitionId, content, replaceExisting).preview();
    }

    /** Locks the competition, revalidates the file and saves all preferences or none. */
    @Transactional(timeout = 60)
    public Result confirm(UUID competitionId, byte[] content, String expectedHash, boolean replaceExisting) {
        if (!CsvNames.sameHash(expectedHash, content)) {
            throw new IllegalArgumentException("El archivo no coincide con la previsualización");
        }
        // The row lock serializes concurrent imports into the same competition.
        if (!competitions.lockIfOpen(competitionId)) {
            throw notAvailable();
        }
        Evaluation evaluation = evaluate(competitionId, content, replaceExisting);
        if (!evaluation.preview().valid()) {
            throw new IllegalArgumentException("Corrige los errores y vuelve a previsualizar");
        }
        int created = 0;
        int replaced = 0;
        for (Parsed item : evaluation.parsed()) {
            save.save(item.teamId(), item.request());
            if (item.replacing()) {
                replaced++;
            } else {
                created++;
            }
        }
        return new Result(created, replaced);
    }

    private Evaluation evaluate(UUID competitionId, byte[] content, boolean replaceExisting) {
        List<List<String>> table = reader.read(content);
        Map<String, List<Team>> byName = new HashMap<>();
        for (Team team : teams.findAll()) {
            byName.computeIfAbsent(team.name().toLowerCase(Locale.ROOT), k -> new ArrayList<>()).add(team);
        }
        Set<UUID> withPreference = new HashSet<>();
        for (TeamPreference preference : preferences.findByCompetitionId(competitionId)) {
            withPreference.add(preference.getTeamId());
        }
        Set<UUID> seenTeams = new HashSet<>();
        List<Row> rows = new ArrayList<>();
        List<Parsed> parsed = new ArrayList<>();
        for (int i = 0; i < table.size(); i++) {
            List<String> cells = table.get(i);
            List<String> errors = new ArrayList<>();
            Team team = resolveTeam(cells.get(0), byName, seenTeams, errors);
            SaveTeamPreferenceRequest request = buildRequest(competitionId, cells, errors);
            boolean replacing = team != null && withPreference.contains(team.id());
            if (replacing && !replaceExisting) {
                errors.add("El equipo ya tiene preferencias en esta competición; "
                        + "usa replaceExisting=true para sustituirlas");
            }
            if (errors.isEmpty() && team != null && request != null) {
                parsed.add(new Parsed(team.id(), request, replacing));
            }
            rows.add(new Row(i + 2, cells.get(0), replacing, errors));
        }
        boolean valid = rows.stream().allMatch(r -> r.errors().isEmpty());
        Preview preview = new Preview(CsvNames.sha256(content), rows.size(), valid, replaceExisting, rows);
        return new Evaluation(preview, parsed);
    }

    private Team resolveTeam(String name, Map<String, List<Team>> byName, Set<UUID> seenTeams, List<String> errors) {
        List<Team> candidates = byName.getOrDefault(name.toLowerCase(Locale.ROOT), List.of());
        if (candidates.isEmpty()) {
            errors.add("No existe un equipo con ese nombre");
            return null;
        }
        if (candidates.size() > 1) {
            errors.add("Hay varios equipos con ese nombre");
            return null;
        }
        Team team = candidates.getFirst();
        if (!team.active()) {
            errors.add("El equipo está inactivo");
        }
        if (!seenTeams.add(team.id())) {
            errors.add("Equipo repetido en el archivo");
        }
        return team;
    }

    private SaveTeamPreferenceRequest buildRequest(UUID competitionId, List<String> cells, List<String> errors) {
        int before = errors.size();
        RestrictionType restriction = parseEnum(RestrictionType.class, cells.get(1), "restriction_type", errors);
        if (restriction == null && errors.size() == before) {
            errors.add("restriction_type es obligatorio (EXCLUDED_DAY o EXCLUDED_HOUR)");
        }
        MatchDay excludedDay = parseEnum(MatchDay.class, cells.get(2), "excluded_day", errors);
        MatchHour excludedHour = parseHour(cells.get(3), "excluded_hour", errors);

        List<DayPreference> days = new ArrayList<>();
        parseDays(cells.get(4), PreferencePriority.FIRST, "days_first", days, errors);
        parseDays(cells.get(5), PreferencePriority.SECOND, "days_second", days, errors);
        List<TimePreference> hours = new ArrayList<>();
        parseHours(cells.get(6), PreferencePriority.FIRST, "hours_first", hours, errors);
        parseHours(cells.get(7), PreferencePriority.SECOND, "hours_second", hours, errors);
        if (hours.isEmpty() && errors.size() == before) {
            errors.add("Indica al menos una hora en hours_first u hours_second");
        }
        if (errors.size() > before) {
            return null;
        }
        try {
            TeamPreferenceValidator.validate(restriction, excludedDay, excludedHour, days, hours);
        } catch (InvalidTeamPreferenceException ex) {
            errors.add(translate(ex.getMessage()));
            return null;
        }
        return new SaveTeamPreferenceRequest(competitionId, restriction, excludedDay, excludedHour,
                days.stream().map(p -> new DayPreferenceDto(p.day(), p.priority())).toList(),
                hours.stream().map(p -> new TimePreferenceDto(p.hour(), p.priority())).toList());
    }

    /** Maps known domain messages (English) to user-facing Spanish; unknown ones get a generic text. */
    private static String translate(String message) {
        String text = message == null ? "" : message;
        if (text.startsWith("At least 3 primary days")) {
            return "Se requieren al menos 3 días en days_first";
        }
        if (text.startsWith("At least 4 primary hours")) {
            return "Al excluir un día se requieren al menos 4 horas en hours_first";
        }
        if (text.startsWith("When restrictionType is EXCLUDED_DAY")) {
            return "Con EXCLUDED_DAY, excluded_day es obligatorio y excluded_hour debe estar vacío";
        }
        if (text.startsWith("When restrictionType is EXCLUDED_HOUR")) {
            return "Con EXCLUDED_HOUR, excluded_hour es obligatorio y excluded_day debe estar vacío";
        }
        if (text.startsWith("Duplicated")) {
            return "Hay días u horas repetidos entre days/hours de primera y segunda prioridad";
        }
        return "Las preferencias no cumplen las reglas de la competición";
    }

    private static void parseDays(String cell, PreferencePriority priority, String label,
            List<DayPreference> out, List<String> errors) {
        for (String token : tokens(cell, label, errors)) {
            MatchDay day = parseEnum(MatchDay.class, token, label, errors);
            if (day != null) {
                out.add(new DayPreference(day, priority));
            }
        }
    }

    private static void parseHours(String cell, PreferencePriority priority, String label,
            List<TimePreference> out, List<String> errors) {
        for (String token : tokens(cell, label, errors)) {
            MatchHour hour = parseHour(token, label, errors);
            if (hour != null) {
                out.add(new TimePreference(hour, priority));
            }
        }
    }

    private static List<String> tokens(String cell, String label, List<String> errors) {
        List<String> tokens = new ArrayList<>();
        if (cell.isEmpty()) {
            return tokens;
        }
        for (String token : cell.split(";", -1)) {
            String trimmed = token.trim();
            if (trimmed.isEmpty()) {
                errors.add("Valor vacío en " + label);
            } else {
                tokens.add(trimmed);
            }
        }
        return tokens;
    }

    private static <E extends Enum<E>> E parseEnum(Class<E> type, String text, String label, List<String> errors) {
        if (text.isEmpty()) {
            return null;
        }
        try {
            return Enum.valueOf(type, text.toUpperCase(Locale.ROOT));
        } catch (IllegalArgumentException ex) {
            errors.add("Valor no válido en " + label + ": " + text);
            return null;
        }
    }

    private static MatchHour parseHour(String text, String label, List<String> errors) {
        if (text.isEmpty()) {
            return null;
        }
        MatchHour hour = HOURS.get(text);
        if (hour == null) {
            errors.add("Hora no válida en " + label + ": " + text
                    + " (valores admitidos: " + String.join(", ", HOURS.keySet()) + ")");
        }
        return hour;
    }

    /** Builds "18:00" style labels from enum names such as H18_00. */
    private static Map<String, MatchHour> hoursByText() {
        Map<String, MatchHour> map = new LinkedHashMap<>();
        for (MatchHour hour : MatchHour.values()) {
            String name = hour.name();
            map.put(name.substring(1, 3) + ":" + name.substring(4, 6), hour);
        }
        return Map.copyOf(map);
    }

    private IllegalArgumentException notAvailable() {
        return new IllegalArgumentException("La competición no existe o está cerrada o archivada");
    }
}
