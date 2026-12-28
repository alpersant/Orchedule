package com.orchedule.field.api;

import com.orchedule.field.api.dto.ApplyFieldWeekPatternRequest;
import com.orchedule.field.api.dto.CopyFieldWeekRequest;
import com.orchedule.field.api.dto.FieldCellDto;
import com.orchedule.field.api.dto.FieldWeekCellsResponse;
import com.orchedule.field.api.dto.FieldWeekGridResponse;
import com.orchedule.field.api.dto.SetFieldWeekCellsRequest;
import com.orchedule.field.application.ApplyFieldWeekPatternService;
import com.orchedule.field.application.CopyFieldWeekService;
import com.orchedule.field.application.GetFieldWeekGridService;
import com.orchedule.field.application.ResetFieldWeekCellsService;
import com.orchedule.field.application.SetFieldWeekCellsService;
import jakarta.validation.Valid;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.DeleteMapping;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.PutMapping;
import org.springframework.web.bind.annotation.RequestBody;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RequestParam;
import org.springframework.web.bind.annotation.RestController;

import java.util.List;
import java.util.Map;
import java.util.UUID;

/** Day-by-hour opening of the fields in a season week. */
@RestController
@RequestMapping("/api/v1/fields/availability/cells")
public class FieldWeekCellsController {

    private final GetFieldWeekGridService getService;
    private final SetFieldWeekCellsService setService;
    private final ResetFieldWeekCellsService resetService;
    private final CopyFieldWeekService copyService;
    private final ApplyFieldWeekPatternService applyService;

    public FieldWeekCellsController(GetFieldWeekGridService getService,
                                    SetFieldWeekCellsService setService,
                                    ResetFieldWeekCellsService resetService,
                                    CopyFieldWeekService copyService,
                                    ApplyFieldWeekPatternService applyService) {
        this.getService = getService;
        this.setService = setService;
        this.resetService = resetService;
        this.copyService = copyService;
        this.applyService = applyService;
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

    /** Copies the cells of a week to other weeks. Without {@code fieldIds}, every field of the source week. */
    @PostMapping("/copy-week")
    public ResponseEntity<Map<String, Integer>> copyWeek(@Valid @RequestBody CopyFieldWeekRequest request) {
        int weeks = copyService.copy(
                request.seasonId(), request.sourceWeek(), request.targetWeeks(), request.fieldIds());
        return ResponseEntity.ok(Map.of("weeksUpdated", weeks));
    }

    /** Gives other fields the same cells one field offers in the week. */
    @PostMapping("/apply-field")
    public ResponseEntity<List<FieldWeekCellsResponse>> applyField(
            @Valid @RequestBody ApplyFieldWeekPatternRequest request) {
        var views = applyService.apply(
                request.seasonId(), request.weekNumber(), request.fromFieldId(), request.toFieldIds());
        return ResponseEntity.ok(views.stream().map(FieldWeekCellsResponse::from).toList());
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
