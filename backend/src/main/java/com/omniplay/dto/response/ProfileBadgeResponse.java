package com.omniplay.dto.response;

import java.time.Instant;
import java.util.UUID;

public record ProfileBadgeResponse(
        UUID id,
        String name,
        String description,
        int xpThreshold,
        Instant awardedAt) {}
