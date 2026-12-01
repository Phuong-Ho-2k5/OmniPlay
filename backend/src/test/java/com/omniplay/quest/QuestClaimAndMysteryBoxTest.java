package com.omniplay.quest;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertNotEquals;
import static org.junit.jupiter.api.Assertions.assertNull;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omniplay.catalog.CatalogInputValidator;
import com.omniplay.catalog.ContentType;
import com.omniplay.common.error.ApiException;
import com.omniplay.common.error.ErrorCode;
import com.omniplay.dto.request.MysteryBoxDrawRequest;
import com.omniplay.dto.response.ContentSummaryResponse;
import com.omniplay.dto.response.QuestClaimResponse.BadgeAwardResponse;
import com.omniplay.mystery.MysteryBoxRepository;
import com.omniplay.mystery.MysteryBoxService;
import com.omniplay.quest.QuestClaimRepository.LockedClaimQuest;
import com.omniplay.quest.QuestClaimRepository.LockedUserRewards;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.List;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class QuestClaimAndMysteryBoxTest {

    @Test
    void claimClaimableQuestAwardsXpLevelsUpAndUnlocksBadges() {
        var repo = mock(QuestClaimRepository.class);
        Instant now = Instant.parse("2026-12-01T05:00:00Z");
        Instant expiresAt = Instant.parse("2026-12-01T17:00:00Z");
        var service = new QuestClaimService(repo, Clock.fixed(now, ZoneOffset.UTC));
        UUID userId = UUID.randomUUID();
        UUID questId = UUID.randomUUID();

        // User at 90 XP (Level 1) claims +15 XP -> 105 XP (Level 2)
        when(repo.lockUserRewards(userId)).thenReturn(Optional.of(new LockedUserRewards(userId, 90, 1)));
        when(repo.lockOwnedQuest(userId, questId))
                .thenReturn(Optional.of(new LockedClaimQuest(questId, "CLAIMABLE", 15, expiresAt)));
        var badge = new BadgeAwardResponse(UUID.randomUUID(), "Chuyên cần", "Đạt 100 XP", 100, now);
        when(repo.unlockEligibleBadges(userId, 105, now)).thenReturn(List.of(badge));

        var resp = service.claim(userId, questId);

        assertEquals("CLAIMED", resp.status());
        assertEquals(15, resp.xpAwarded());
        assertEquals(105, resp.totalXp());
        assertEquals(2, resp.level());
        assertEquals(1, resp.newBadges().size());
        verify(repo).markClaimed(questId, now);
        verify(repo).updateUserXpAndLevel(userId, 105, 2);
    }

    @Test
    void alreadyClaimedQuestStaysIdempotentEvenAfterExpiry() {
        var repo = mock(QuestClaimRepository.class);
        Instant afterExpiry = Instant.parse("2026-12-02T01:00:00Z");
        Instant expiresAt = Instant.parse("2026-12-01T17:00:00Z");
        var service = new QuestClaimService(repo, Clock.fixed(afterExpiry, ZoneOffset.UTC));
        UUID userId = UUID.randomUUID();
        UUID questId = UUID.randomUUID();

        when(repo.lockUserRewards(userId)).thenReturn(Optional.of(new LockedUserRewards(userId, 40, 1)));
        when(repo.lockOwnedQuest(userId, questId))
                .thenReturn(Optional.of(new LockedClaimQuest(questId, "CLAIMED", 10, expiresAt)));

        var resp = service.claim(userId, questId);

        assertEquals("CLAIMED", resp.status());
        assertEquals(0, resp.xpAwarded());
        assertEquals(40, resp.totalXp());
        verify(repo, never()).updateUserXpAndLevel(any(), any(Integer.class), any(Integer.class));
    }

    @Test
    void claimActiveOrExpiredQuestIsRejectedWithoutAwardingXp() {
        var repo = mock(QuestClaimRepository.class);
        Instant beforeExpiry = Instant.parse("2026-12-01T05:00:00Z");
        Instant expiresAt = Instant.parse("2026-12-01T17:00:00Z");
        UUID userId = UUID.randomUUID();
        UUID questId = UUID.randomUUID();

        when(repo.lockUserRewards(userId)).thenReturn(Optional.of(new LockedUserRewards(userId, 0, 1)));
        when(repo.lockOwnedQuest(userId, questId))
                .thenReturn(Optional.of(new LockedClaimQuest(questId, "ACTIVE", 10, expiresAt)));

        var serviceBefore = new QuestClaimService(repo, Clock.fixed(beforeExpiry, ZoneOffset.UTC));
        ApiException notDone = assertThrows(ApiException.class, () -> serviceBefore.claim(userId, questId));
        assertEquals(ErrorCode.QUEST_NOT_COMPLETED, notDone.code());

        // Claimable quest after midnight expiry -> QUEST_EXPIRED
        when(repo.lockOwnedQuest(userId, questId))
                .thenReturn(Optional.of(new LockedClaimQuest(questId, "CLAIMABLE", 10, expiresAt)));
        var serviceAfter = new QuestClaimService(repo, Clock.fixed(expiresAt, ZoneOffset.UTC));
        ApiException expired = assertThrows(ApiException.class, () -> serviceAfter.claim(userId, questId));
        assertEquals(ErrorCode.QUEST_EXPIRED, expired.code());
    }

    @Test
    void mysteryBoxRejectsPostAndInvalidDurationAndHandlesFoundNoAlternativeEmpty() {
        var repo = mock(MysteryBoxRepository.class);
        var service = new MysteryBoxService(repo, new CatalogInputValidator());
        UUID userId = UUID.randomUUID();

        // POST is forbidden
        ApiException postEx = assertThrows(
                ApiException.class,
                () -> service.draw(userId, new MysteryBoxDrawRequest("POST", null, null, null)));
        assertEquals(ErrorCode.VALIDATION_ERROR, postEx.code());

        // maxDurationSeconds <= 0 is forbidden
        ApiException durEx = assertThrows(
                ApiException.class,
                () -> service.draw(userId, new MysteryBoxDrawRequest("MUSIC", null, 0, null)));
        assertEquals(ErrorCode.VALIDATION_ERROR, durEx.code());

        // EMPTY when no matching media
        when(repo.findMatchingAvailableMediaIds(ContentType.VIDEO, null, 60)).thenReturn(List.of());
        var empty = service.draw(userId, new MysteryBoxDrawRequest("VIDEO", null, 60, null));
        assertEquals("EMPTY", empty.result());
        assertNull(empty.media());

        // FOUND excludes excludeMediaId when alternative exists
        UUID id1 = UUID.randomUUID();
        UUID id2 = UUID.randomUUID();
        var summary1 = new ContentSummaryResponse(id1, ContentType.MUSIC, "Bài 1", "Mô tả", null, 30, List.of(), false);
        var summary2 = new ContentSummaryResponse(id2, ContentType.MUSIC, "Bài 2", "Mô tả", null, 30, List.of(), false);
        when(repo.findMatchingAvailableMediaIds(ContentType.MUSIC, null, 120)).thenReturn(List.of(id1, id2));
        when(repo.findMediaSummary(userId, id2)).thenReturn(Optional.of(summary2));

        var found = service.draw(userId, new MysteryBoxDrawRequest("MUSIC", null, 120, id1.toString()));
        assertEquals("FOUND", found.result());
        assertNotEquals(id1, found.media().id());
        assertEquals(id2, found.media().id());

        // NO_ALTERNATIVE when only excludeMediaId matches
        when(repo.findMatchingAvailableMediaIds(ContentType.MUSIC, null, 120)).thenReturn(List.of(id1));
        when(repo.findMediaSummary(userId, id1)).thenReturn(Optional.of(summary1));
        var noAlt = service.draw(userId, new MysteryBoxDrawRequest("MUSIC", null, 120, id1.toString()));
        assertEquals("NO_ALTERNATIVE", noAlt.result());
        assertEquals(id1, noAlt.media().id());
    }
}
