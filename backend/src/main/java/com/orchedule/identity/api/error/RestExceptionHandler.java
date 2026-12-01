package com.orchedule.identity.api.error;

import com.orchedule.identity.application.exception.AlreadyExistsException;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.MethodArgumentNotValidException;
import org.springframework.web.bind.annotation.ExceptionHandler;
import org.springframework.web.bind.annotation.RestControllerAdvice;

import java.time.OffsetDateTime;
import java.util.stream.Collectors;

/**
 * Errores específicos del contrato de identidad.
 * Los errores de Spring MVC y los inesperados se delegan al advice global;
 * no se capturan aquí con Exception para no convertir errores 4xx en 500.
 */
@RestControllerAdvice(assignableTypes = com.orchedule.identity.api.AuthController.class)
public class RestExceptionHandler {

    @ExceptionHandler(AlreadyExistsException.class)
    public ResponseEntity<ApiError> handleAlreadyExists(AlreadyExistsException ex) {
        return ResponseEntity.status(HttpStatus.CONFLICT).body(new ApiError(
                "USER_ALREADY_EXISTS",
                ex.getMessage(),
                OffsetDateTime.now()
        ));
    }

    @ExceptionHandler(MethodArgumentNotValidException.class)
    public ResponseEntity<ApiError> handleValidation(MethodArgumentNotValidException ex) {
        String message = ex.getBindingResult().getFieldErrors().stream()
                .map(err -> err.getField() + ": " + err.getDefaultMessage())
                .collect(Collectors.joining("; "));

        return ResponseEntity.badRequest().body(new ApiError(
                "VALIDATION_ERROR",
                message,
                OffsetDateTime.now()
        ));
    }
}
