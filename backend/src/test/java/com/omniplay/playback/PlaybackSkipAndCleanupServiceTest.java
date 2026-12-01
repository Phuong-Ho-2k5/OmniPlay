package com.omniplay.playback;

import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.mock;
import static org.mockito.Mockito.never;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

import com.omniplay.catalog.CatalogInputValidator;
import com.omniplay.common.error.ApiException;
import com.omniplay.common.error.ErrorCode;
import com.omniplay.dto.request.CleanupSuggestionActionRequest;
import com.omniplay.dto.request.RecordSkipRequest;
import com.omniplay.playback.PlaybackSkipRepository.AttemptLookup;
import com.omniplay.playback.PlaybackSkipRepository.LockedAttempt;
import com.omniplay.playback.PlaybackSkipRepository.LockedPlaylistItem;
import com.omniplay.playlist.CleanupSuggestionRepository;
import com.omniplay.playlist.CleanupSuggestionRepository.LockedCleanupItem;
import com.omniplay.playlist.CleanupSuggestionService;
import java.time.Clock;
import java.time.Instant;
import java.time.ZoneOffset;
import java.util.Optional;
import java.util.UUID;
import org.junit.jupiter.api.Test;

class PlaybackSkipAndCleanupServiceTest {

    private final CatalogInputValidator validator = new CatalogInputValidator();

    @Test
    void validManualNextFrom5To6TriggersCleanupSuggestion() {
        var repo = mock(PlaybackSkipRepository.class);
        var service = new PlaybackSkipService(repo, validator);
        UUID userId = UUID.randomUUID();
        UUID attemptId = UUID.randomUUID();
        UUID playlistId = UUID.randomUUID();
        UUID itemId = UUID.randomUUID();

        when(repo.lockUser(userId)).thenReturn(true);
        when(repo.findAttemptUnlocked(attemptId))
                .thenReturn(Optional.of(new AttemptLookup(attemptId, userId, itemId)));
        when(repo.lockOwnedPlaylistItem(itemId, userId))
                .thenReturn(Optional.of(new LockedPlaylistItem(itemId, playlistId, 0, 5, false)));
        when(repo.lockAttempt(attemptId))
                .thenReturn(Optional.of(new LockedAttempt(attemptId, userId, itemId, false)));
        when(repo.hasNextPlaylistItem(playlistId, 0)).thenReturn(true);
        when(repo.incrementSkipCountAndResetDismissed(itemId)).thenReturn(6);

        var resp = service.recordSkip(userId, new RecordSkipRequest(attemptId.toString()));

        assertTrue(resp.recorded());
        assertEquals(6, resp.skipCount());
        assertTrue(resp.suggestionVisible());
        verify(repo).markAttemptSkipRecorded(attemptId);
        verify(repo).incrementSkipCountAndResetDismissed(itemId);
    }

    @Test
    void duplicateAttemptSkipIsIdempotentAndDoesNotIncrementAgain() {
        var repo = mock(PlaybackSkipRepository.class);
        var service = new PlaybackSkipService(repo, validator);
        UUID userId = UUID.randomUUID();
        UUID attemptId = UUID.randomUUID();
        UUID playlistId = UUID.randomUUID();
        UUID itemId = UUID.randomUUID();

        when(repo.lockUser(userId)).thenReturn(true);
        when(repo.findAttemptUnlocked(attemptId))
                .thenReturn(Optional.of(new AttemptLookup(attemptId, userId, itemId)));
        when(repo.lockOwnedPlaylistItem(itemId, userId))
                .thenReturn(Optional.of(new LockedPlaylistItem(itemId, playlistId, 0, 6, false)));
        when(repo.lockAttempt(attemptId))
                .thenReturn(Optional.of(new LockedAttempt(attemptId, userId, itemId, true)));

        var resp = service.recordSkip(userId, new RecordSkipRequest(attemptId.toString()));

        assertFalse(resp.recorded());
        assertEquals(6, resp.skipCount());
        verify(repo, never()).incrementSkipCountAndResetDismissed(any());
    }

    @Test
    void lastItemInPlaylistDoesNotCountAsValidSkip() {
        var repo = mock(PlaybackSkipRepository.class);
        var service = new PlaybackSkipService(repo, validator);
        UUID userId = UUID.randomUUID();
        UUID attemptId = UUID.randomUUID();
        UUID playlistId = UUID.randomUUID();
        UUID itemId = UUID.randomUUID();

        when(repo.lockUser(userId)).thenReturn(true);
        when(repo.findAttemptUnlocked(attemptId))
                .thenReturn(Optional.of(new AttemptLookup(attemptId, userId, itemId)));
        when(repo.lockOwnedPlaylistItem(itemId, userId))
                .thenReturn(Optional.of(new LockedPlaylistItem(itemId, playlistId, 2, 5, false)));
        when(repo.lockAttempt(attemptId))
                .thenReturn(Optional.of(new LockedAttempt(attemptId, userId, itemId, false)));
        when(repo.hasNextPlaylistItem(playlistId, 2)).thenReturn(false);

        var resp = service.recordSkip(userId, new RecordSkipRequest(attemptId.toString()));

        assertFalse(resp.recorded());
        assertEquals(5, resp.skipCount());
        verify(repo, never()).markAttemptSkipRecorded(any());
    }

    @Test
    void crossUserAttemptIsRejectedWithAttemptNotFound() {
        var repo = mock(PlaybackSkipRepository.class);
        var service = new PlaybackSkipService(repo, validator);
        UUID ownerId = UUID.randomUUID();
        UUID attackerId = UUID.randomUUID();
        UUID attemptId = UUID.randomUUID();

        when(repo.lockUser(attackerId)).thenReturn(true);
        when(repo.findAttemptUnlocked(attemptId))
                .thenReturn(Optional.of(new AttemptLookup(attemptId, ownerId, UUID.randomUUID())));

        ApiException ex = assertThrows(
                ApiException.class,
                () -> service.recordSkip(attackerId, new RecordSkipRequest(attemptId.toString())));
        assertEquals(ErrorCode.ATTEMPT_NOT_FOUND, ex.code());
    }

    @Test
    void cleanupActionsKeepDismissRemoveAndCrossUserOwnership() {
        var repo = mock(CleanupSuggestionRepository.class);
        Instant now = Instant.parse("2026-12-01T01:00:00Z");
        var service = new CleanupSuggestionService(repo, Clock.fixed(now, ZoneOffset.UTC));
        UUID ownerId = UUID.randomUUID();
        UUID attackerId = UUID.randomUUID();
        UUID playlistId = UUID.randomUUID();
        UUID itemId = UUID.randomUUID();

        when(repo.lockUser(ownerId)).thenReturn(true);
        when(repo.lockUser(attackerId)).thenReturn(true);
        when(repo.lockItemWithOwner(itemId))
                .thenReturn(Optional.of(new LockedCleanupItem(itemId, playlistId, ownerId, 6, false)));

        // KEEP resets skipCount to 0
        var keep = service.applyAction(ownerId, itemId, new CleanupSuggestionActionRequest("KEEP"));
        assertFalse(keep.removed());
        assertEquals(0, keep.skipCount());
        assertFalse(keep.suggestionVisible());
        verify(repo).resetSkipCount(itemId);

        // DISMISS keeps skipCount but hides suggestion
        var dismiss = service.applyAction(ownerId, itemId, new CleanupSuggestionActionRequest("DISMISS"));
        assertFalse(dismiss.removed());
        assertEquals(6, dismiss.skipCount());
        assertFalse(dismiss.suggestionVisible());
        verify(repo).dismissSuggestion(itemId);

        // Cross-user rejected with NOT_FOUND
        ApiException cross = assertThrows(
                ApiException.class,
                () -> service.applyAction(attackerId, itemId, new CleanupSuggestionActionRequest("REMOVE")));
        assertEquals(ErrorCode.NOT_FOUND, cross.code());

        // REMOVE deletes item
        var remove = service.applyAction(ownerId, itemId, new CleanupSuggestionActionRequest("REMOVE"));
        assertTrue(remove.removed());
        verify(repo).removeItem(itemId, playlistId, now);

        // Idempotent second REMOVE when item is already deleted -> 200 removed=true
        when(repo.lockItemWithOwner(itemId)).thenReturn(Optional.empty());
        var removeAgain = service.applyAction(ownerId, itemId, new CleanupSuggestionActionRequest("REMOVE"));
        assertTrue(removeAgain.removed());

        // KEEP on already deleted item -> NOT_FOUND
        ApiException keepMissing = assertThrows(
                ApiException.class,
                () -> service.applyAction(ownerId, itemId, new CleanupSuggestionActionRequest("KEEP")));
        assertEquals(ErrorCode.NOT_FOUND, keepMissing.code());
    }
}
