package com.orchedule;

import com.orchedule.infrastructure.security.JwtAuthenticationFilter;
import com.orchedule.testsupport.AbstractSpringIntegrationTest;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.context.ApplicationContext;
import org.springframework.core.env.Environment;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;

import static org.assertj.core.api.Assertions.assertThat;

/**
 * Arranca la aplicación completa con un Tomcat real y PostgreSQL real. Es la red de seguridad contra
 * fallos que los tests unitarios no ven: un filtro mal registrado, una entidad JPA que no encaja con
 * las migraciones, una propiedad obligatoria ausente o un proxy que rompe un bean al iniciar.
 */
class ApplicationStartupIntegrationTest extends AbstractSpringIntegrationTest {

    private static final HttpClient HTTP = HttpClient.newBuilder()
            .connectTimeout(Duration.ofSeconds(5))
            .build();

    @Autowired
    private ApplicationContext context;

    @Autowired
    private Environment environment;

    @Test
    void theApplicationStartsWithARealServletContainer() {
        Integer port = environment.getProperty("local.server.port", Integer.class);

        assertThat(port).isNotNull().isPositive();
    }

    @Test
    void theJwtFilterIsCreatedByTheSecurityConfigAndNotRegisteredAsABean() {
        // Registrarlo como bean permite que Spring Modulith lo envuelva en un proxy CGLIB y rompe el arranque.
        assertThat(context.getBeansOfType(JwtAuthenticationFilter.class)).isEmpty();
    }

    @Test
    void theHealthEndpointIsPublicOverHttp() throws Exception {
        HttpResponse<String> response = get("/actuator/health");

        assertThat(response.statusCode()).isEqualTo(200);
        assertThat(response.body()).contains("UP");
    }

    @Test
    void aProtectedEndpointRejectsAnonymousRequestsThroughTheRealFilterChain() throws Exception {
        HttpResponse<String> response = get("/api/v1/seasons/search");

        assertThat(response.statusCode()).isEqualTo(401);
    }

    private HttpResponse<String> get(String path) throws IOException, InterruptedException {
        int port = environment.getRequiredProperty("local.server.port", Integer.class);
        HttpRequest request = HttpRequest.newBuilder(URI.create("http://localhost:" + port + path))
                .timeout(Duration.ofSeconds(10))
                .GET()
                .build();
        return HTTP.send(request, HttpResponse.BodyHandlers.ofString());
    }
}
