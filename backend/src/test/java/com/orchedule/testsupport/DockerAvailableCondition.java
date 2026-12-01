package com.orchedule.testsupport;

import org.junit.jupiter.api.extension.ConditionEvaluationResult;
import org.junit.jupiter.api.extension.ExecutionCondition;
import org.junit.jupiter.api.extension.ExtensionContext;
import org.testcontainers.DockerClientFactory;

/**
 * Omite la clase de test si no hay Docker, salvo con {@code -Dorchedule.it.requireDocker=true},
 * donde falla de forma explícita para que CI nunca pase en verde sin ejecutarlos.
 */
public final class DockerAvailableCondition implements ExecutionCondition {

    private static final String REQUIRE_DOCKER_PROPERTY = "orchedule.it.requireDocker";

    @Override
    public ConditionEvaluationResult evaluateExecutionCondition(ExtensionContext context) {
        if (DockerClientFactory.instance().isDockerAvailable()) {
            return ConditionEvaluationResult.enabled("Docker disponible");
        }
        if (Boolean.getBoolean(REQUIRE_DOCKER_PROPERTY)) {
            throw new IllegalStateException("Docker es obligatorio para los tests de integración");
        }
        return ConditionEvaluationResult.disabled("Docker no está disponible: tests de integración omitidos");
    }
}
