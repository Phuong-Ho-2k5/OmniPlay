package com.omniplay.playback;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;

import com.omniplay.playback.PlaybackSegmentMerger.Interval;
import java.math.BigDecimal;
import java.util.List;
import org.junit.jupiter.api.Test;

class PlaybackSegmentMergerTest {

    @Test
    void overlappingSegments0To60And50To90MergeTo90AndComplete() {
        var intervals = List.of(
                new Interval(new BigDecimal("0"), new BigDecimal("60")),
                new Interval(new BigDecimal("50"), new BigDecimal("90")));

        BigDecimal merged = PlaybackSegmentMerger.mergeTotalSeconds(intervals);
        assertEquals(0, new BigDecimal("90").compareTo(merged));
        assertTrue(PlaybackSegmentMerger.isCompleted(merged, 100));
    }

    @Test
    void unsortedDisjointAndNestedSegmentsMergeAccuratelyWithoutDoubleCounting() {
        var intervals = List.of(
                new Interval(new BigDecimal("40"), new BigDecimal("60")),
                new Interval(new BigDecimal("20"), new BigDecimal("30")), // nested inside 15..45
                new Interval(new BigDecimal("0"), new BigDecimal("20")),
                new Interval(new BigDecimal("15"), new BigDecimal("45")),
                new Interval(new BigDecimal("70"), new BigDecimal("80")));

        // [0..60] (60s) + [70..80] (10s) = 70s
        BigDecimal merged = PlaybackSegmentMerger.mergeTotalSeconds(intervals);
        assertEquals(0, new BigDecimal("70").compareTo(merged));
    }

    @Test
    void ninetyPercentThresholdUsesExactDecimalComparison() {
        // 90% of 33s = 29.7s
        assertFalse(PlaybackSegmentMerger.isCompleted(new BigDecimal("29.69"), 33));
        assertTrue(PlaybackSegmentMerger.isCompleted(new BigDecimal("29.7"), 33));
        assertFalse(PlaybackSegmentMerger.isCompleted(new BigDecimal("89.99"), 100));
        assertTrue(PlaybackSegmentMerger.isCompleted(new BigDecimal("90.00"), 100));
    }

    @Test
    void emptyOrZeroDurationNeverCompletes() {
        assertEquals(0, BigDecimal.ZERO.compareTo(PlaybackSegmentMerger.mergeTotalSeconds(List.of())));
        assertEquals(0, BigDecimal.ZERO.compareTo(PlaybackSegmentMerger.mergeTotalSeconds(null)));
        assertFalse(PlaybackSegmentMerger.isCompleted(BigDecimal.ZERO, 100));
        assertFalse(PlaybackSegmentMerger.isCompleted(new BigDecimal("10"), 0));
        assertFalse(PlaybackSegmentMerger.isCompleted(null, 100));
    }
}
