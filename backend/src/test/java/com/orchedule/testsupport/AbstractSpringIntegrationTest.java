package com.orchedule.testsupport;

import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Tag;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.webmvc.test.autoconfigure.AutoConfigureMockMvc;
import org.springframework.test.context.DynamicPropertyRegistry;
import org.springframework.test.context.DynamicPropertySource;

/**
 * Base de los tests que arrancan la aplicación completa contra PostgreSQL real, con servidor Tomcat
 * en un puerto aleatorio (detecta fallos que solo aparecen al iniciar el contenedor servlet) y
 * MockMvc para ejercitar la cadena de seguridad real.
 *
 * <p>Todas las subclases comparten la misma configuración, así que Spring reutiliza un único contexto.
 * No se activa ningún perfil: los valores necesarios se inyectan aquí y nada depende de
 * {@code application-local.yml} ni de secretos reales.</p>
 */
@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@AutoConfigureMockMvc
@RequiresDocker
@Tag("integration")
public abstract class AbstractSpringIntegrationTest {

    /** Solo para tests: clave HMAC de más de 256 bits. */
    private static final String TEST_JWT_SECRET =
            "orchedule-integration-test-only-secret-orchedule-integration-test-only-secret";

    @DynamicPropertySource
    static void applicationProperties(DynamicPropertyRegistry registry) {
        PostgresTestSupport.ensureStarted();
        registry.add("spring.datasource.url", PostgresTestSupport::jdbcUrl);
        registry.add("spring.datasource.username", PostgresTestSupport::username);
        registry.add("spring.datasource.password", PostgresTestSupport::password);
        registry.add("security.jwt.secret", () -> TEST_JWT_SECRET);
        registry.add("security.jwt.access-token-expiration-seconds", () -> 900);
        registry.add("security.jwt.refresh-token-expiration-seconds", () -> 86_400);
    }

    @BeforeEach
    void resetDatabase() {
        PostgresTestSupport.resetData();
    }
}
