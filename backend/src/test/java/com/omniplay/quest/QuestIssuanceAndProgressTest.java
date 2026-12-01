package com.omniplay.quest;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.ArgumentMatchers.eq;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omniplay.catalog.ContentType;
import com.omniplay.common.error.ApiException;
import com.omniplay.common.error.ErrorCode;
import com.omniplay.playback.PlaybackSegmentMerger.Interval;
import com.omniplay.quest.QuestProgressRepository.LockedQuest;
import com.omniplay.quest.QuestProgressRepository.MediaProfile;
import com.omniplay.quest.QuestProgressRepository.QuestSetWindow;
import com.omniplay.quest.QuestRepository.QuestTemplateRow;
import java.math.BigDecimal;
import java.time.Clock;
import java.time.Instant;
import java.time.LocalDate;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;
import java.util.Set;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class QuestIssuanceAndProgressTest {

    @Test
    void ensureTodayThrowsConfigurationInvalidWhenFewerThanTwoRandomTemplatesEligible() {
        var repo = mock(QuestRepository.class);
        Instant now = Instant.parse("2026-12-01T02:00:00Z"); // 09:00 UTC+7
        var service = new QuestService(repo, Clock.fixed(now, ZoneOffset.UTC));
        UUID userId = UUID.randomUUID();
        LocalDate questDate = LocalDate.of(2026, 12, 1);

        when(repo.lockUser(userId)).thenReturn(true);
        when(repo.findQuestSet(userId, questDate)).thenReturn(Optional.empty());
        when(repo.findActiveTemplates()).thenReturn(List.of(
                new QuestTemplateRow(UUID.randomUUID(), "Q01", "Cố định 1", null, null, "ANY", true, 1, 10),
                new QuestTemplateRow(UUID.randomUUID(), "Q02", "Cố định 2", ContentType.MUSIC, null, "ANY", true, 1, 10),
                new QuestTemplateRow(UUID.randomUUID(), "Q03", "Ngẫu nhiên 1", ContentType.VIDEO, null, "ANY", false, 1, 10),
                new QuestTemplateRow(UUID.randomUUID(), "Q04", "Đã lưu", null, null, "SAVED", false, 1, 15)));
        when(repo.countAvailableMedia(any(), any())).thenReturn(5);
        when(repo.findAvailableSavedMediaIds(eq(userId), any(), any())).thenReturn(List.of()); // user has 0 saved

        ApiException ex = assertThrows(ApiException.class, () -> service.ensureToday(userId));
        assertEquals(ErrorCode.QUEST_CONFIGURATION_INVALID, ex.code());
    }

    @Test
    void progressReportAfterExpiresAtDoesNotCreditAnyQuest() {
        var repo = mock(QuestProgressRepository.class);
        var evaluator = new QuestProgressEvaluator(repo);
        UUID mediaId = UUID.randomUUID();
        UUID progressId = UUID.randomUUID();
        Instant issuedAt = Instant.parse("2026-11-30T02:00:00Z");
        Instant expiresAt = Instant.parse("2026-11-30T17:00:00Z"); // 00:00 UTC+7 next day

        var updates = evaluator.evaluate(
                mediaId,
                progressId,
                60,
                new QuestSetWindow(UUID.randomUUID(), issuedAt, expiresAt),
                expiresAt); // exactly at expiry -> must be rejected

        assertTrue(updates.isEmpty());
        verify(repo, never()).findEligibleQuestIntervals(any(), any(), any(), any());
    }

    @Test
    void oneMediaCompletionCanCreditMultipleMatchingQuestsAndRespectsSavedSnapshot() {
        var repo = mock(QuestProgressRepository.class);
        var evaluator = new QuestProgressEvaluator(repo);
        UUID mediaId = UUID.randomUUID();
        UUID progressId = UUID.randomUUID();
        UUID setId = UUID.randomUUID();
        UUID genreId = UUID.randomUUID();
        UUID qAnyId = UUID.randomUUID();
        UUID qMusicId = UUID.randomUUID();
        UUID qSavedNotInSnapshotId = UUID.randomUUID();
        UUID qAlreadyCreditedId = UUID.randomUUID();

        Instant issuedAt = Instant.parse("2026-12-01T01:00:00Z");
        Instant expiresAt = Instant.parse("2026-12-01T17:00:00Z");
        Instant receivedAt = Instant.parse("2026-12-01T02:00:00Z");

        when(repo.findEligibleQuestIntervals(progressId, setId, issuedAt, expiresAt))
                .thenReturn(List.of(new Interval(BigDecimal.ZERO, new BigDecimal("54")))); // 54/60 = 90%
        when(repo.findMediaProfile(mediaId))
                .thenReturn(Optional.of(new MediaProfile(ContentType.MUSIC, Set.of(genreId))));
        when(repo.lockQuestsBySet(setId)).thenReturn(List.of(
                new LockedQuest(qAnyId, 1, "ANY", null, null, 1, 0, "ACTIVE"),
                new LockedQuest(qMusicId, 2, "ANY", ContentType.MUSIC, genreId, 2, 0, "ACTIVE"),
                new LockedQuest(qSavedNotInSnapshotId, 3, "SAVED", null, null, 1, 0, "ACTIVE"),
                new LockedQuest(qAlreadyCreditedId, 4, "ANY", ContentType.MUSIC, null, 2, 1, "ACTIVE")));
        // Media is NOT in the snapshot for qSavedNotInSnapshotId
        when(repo.findEligibleSavedQuestIdsForMedia(List.of(qSavedNotInSnapshotId), mediaId))
                .thenReturn(Set.of());
        when(repo.insertQuestMediaCredit(qAnyId, mediaId, receivedAt)).thenReturn(true);
        when(repo.insertQuestMediaCredit(qMusicId, mediaId, receivedAt)).thenReturn(true);
        // Same media already credited once for qAlreadyCreditedId -> ON CONFLICT DO NOTHING returns false
        when(repo.insertQuestMediaCredit(qAlreadyCreditedId, mediaId, receivedAt)).thenReturn(false);

        var updates = evaluator.evaluate(
                mediaId,
                progressId,
                60,
                new QuestSetWindow(setId, issuedAt, expiresAt),
                receivedAt);

        assertEquals(2, updates.size());
        assertEquals(qAnyId, updates.get(0).questId());
        assertEquals(1, updates.get(0).progressCount());
        assertEquals("CLAIMABLE", updates.get(0).status());

        assertEquals(qMusicId, updates.get(1).questId());
        assertEquals(1, updates.get(1).progressCount());
        assertEquals("ACTIVE", updates.get(1).status());

        verify(repo, never()).updateQuestProgress(eq(qSavedNotInSnapshotId), any(Integer.class), any());
        verify(repo, never()).updateQuestProgress(eq(qAlreadyCreditedId), any(Integer.class), any());
    }
}
