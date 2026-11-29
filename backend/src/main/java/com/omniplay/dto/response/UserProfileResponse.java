package com.omniplay.dto.response;

import java.util.List;
import java.util.UUID;

public record UserProfileResponse(
        UUID userId,
        String email,
        String displayName,
        int totalXp,
        int level,
        List<ProfileBadgeResponse> badges) {
    public UserProfileResponse {
        badges = List.copyOf(badges);
    }
}
