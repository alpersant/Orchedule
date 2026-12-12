package com.orchedule.field.infrastructure.integration;

import com.orchedule.field.application.port.ImportVenuePort;
import org.springframework.jdbc.core.namedparam.NamedParameterJdbcTemplate;
import org.springframework.stereotype.Component;

import java.util.Map;
import java.util.UUID;

/** Parameterized JDBC queries; the locking variant must run inside a transaction. */
@Component
public class JdbcImportVenuePort implements ImportVenuePort {
    private static final String ACTIVE = "from venue where id = :id and active = true and status = 'ACTIVE'";
    private final NamedParameterJdbcTemplate jdbc;

    public JdbcImportVenuePort(NamedParameterJdbcTemplate jdbc) {
        this.jdbc = jdbc;
    }

    @Override
    public boolean isActive(UUID venueId) {
        return Boolean.TRUE.equals(jdbc.queryForObject(
                "select exists(select 1 " + ACTIVE + ")", Map.of("id", venueId), Boolean.class));
    }

    @Override
    public boolean lockIfActive(UUID venueId) {
        return !jdbc.queryForList("select id " + ACTIVE + " for update", Map.of("id", venueId), UUID.class).isEmpty();
    }
}
