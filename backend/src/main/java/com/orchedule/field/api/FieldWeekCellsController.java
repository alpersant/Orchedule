package com.orchedule.field.api;

import com.orchedule.field.api.dto.FieldCellDto;
import com.orchedule.field.api.dto.FieldWeekCellsResponse;
import com.orchedule.field.api.dto.FieldWeekGridResponse;
import com.orchedule.field.api.dto.SetFieldWeekCellsRequest;
import com.orchedule.field.application.GetFieldWeekGridService;
import com.orchedule.field.application.ResetFieldWeekCellsService;
import com.orchedule.field.application.SetFieldWeekCellsService;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.UUID;

/** Day-by-hour opening of the fields in a season week. */
@RestController
@RequestMapping("/api/v1/fields/availability/cells")
public class FieldWeekCellsController {

    private final GetFieldWeekGridService getService;
    private final SetFieldWeekCellsService setService;
    private final ResetFieldWeekCellsService resetService;

    public FieldWeekCellsController(GetFieldWeekGridService getService,
                                    SetFieldWeekCellsService setService,
                                    ResetFieldWeekCellsService resetService) {
        this.getService = getService;
        this.setService = setService;
        this.resetService = resetService;
    }

    @GetMapping
    public ResponseEntity<FieldWeekGridResponse> get(@RequestParam UUID seasonId, @RequestParam int weekNumber) {
        var fields = getService.getForWeek(seasonId, weekNumber).stream()
                .map(FieldWeekCellsResponse::from)
                .toList();
        return ResponseEntity.ok(new FieldWeekGridResponse(seasonId, weekNumber, fields));
    }

    @PutMapping
    public ResponseEntity<FieldWeekCellsResponse> set(@Valid @RequestBody SetFieldWeekCellsRequest request) {
        var view = setService.set(
                request.seasonId(),
                request.weekNumber(),
                request.fieldId(),
                request.openCells().stream().map(FieldCellDto::toCell).toList());
        return ResponseEntity.ok(FieldWeekCellsResponse.from(view));
    }

    /** Without {@code fieldId}, every field of the week goes back to its base opening. */
    @DeleteMapping
    public ResponseEntity<Void> reset(@RequestParam UUID seasonId,
                                      @RequestParam int weekNumber,
                                      @RequestParam(required = false) UUID fieldId) {
        resetService.reset(seasonId, weekNumber, fieldId);
        return ResponseEntity.noContent().build();
    }
}
