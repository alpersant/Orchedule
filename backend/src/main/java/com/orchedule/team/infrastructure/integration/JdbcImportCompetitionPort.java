package com.orchedule.team.infrastructure.integration;

import com.orchedule.team.application.port.ImportCompetitionPort;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Component;

import java.util.Map;
import java.util.UUID;

/** Parameterized JDBC queries; the locking variant must run inside a transaction. */
@Component
public class JdbcImportCompetitionPort implements ImportCompetitionPort {
    private static final String OPEN = "from competition where id = :id and status in ('DRAFT','ACTIVE')";
    private final NamedParameterJdbcTemplate jdbc;

    public JdbcImportCompetitionPort(NamedParameterJdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public boolean isOpen(UUID competitionId) {
        return Boolean.TRUE.equals(jdbc.queryForObject(
                "select exists(select 1 " + OPEN + ")", Map.of("id", competitionId), Boolean.class));
    }

    @Override
    public boolean lockIfOpen(UUID competitionId) {
        return !jdbc.queryForList("select id " + OPEN + " for update",
                Map.of("id", competitionId), UUID.class).isEmpty();
    }
}
