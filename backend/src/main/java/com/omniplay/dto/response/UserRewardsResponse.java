package com.omniplay.dto.response;

import java.util.List;

public record UserRewardsResponse(
        int totalXp,
        int level,
        int xpInCurrentLevel,
        int xpToNextLevel,
        List<ProfileBadgeResponse> badges) {
    public UserRewardsResponse {
        badges = List.copyOf(badges);
    }
}
