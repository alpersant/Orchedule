package com.orchedule.field.application;

import com.orchedule.field.domain.Field;
import com.orchedule.field.domain.FieldWeekCalendar;
import com.orchedule.field.domain.FieldWeekSlot;

import java.util.List;

/** A field in one week: the cells it really offers and the overrides that produce them. */
public record FieldWeekView(Field field, List<FieldWeekCalendar.Cell> openCells, List<FieldWeekSlot> overrides) {}
