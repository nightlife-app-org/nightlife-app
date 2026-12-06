import {
  BadRequestException,
  ConflictException,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { JwtService } from '@nestjs/jwt';
import type { Env } from '../config/env.js';
import { UsersService } from '../users/users.service.js';
import type { User } from '../users/user.entity.js';
import { ageOn } from './age.js';
import type { LoginDto, RegisterDto, TokenPairDto } from './dto/auth.dto.js';
import { hashPassword, verifyPassword } from './password.js';

interface RefreshPayload {
  sub: string;
  ver: number;
  typ: 'refresh';
}

@Injectable()
export class AuthService {
  constructor(
    private readonly users: UsersService,
    private readonly jwt: JwtService,
    private readonly config: ConfigService<Env, true>,
  ) {}

  async register(dto: RegisterDto): Promise<TokenPairDto> {
    const minAge = this.config.get('MIN_AGE', { infer: true });
    if (ageOn(dto.dateOfBirth) < minAge) {
      throw new BadRequestException(
        `You must be at least ${minAge} to sign up`,
      );
    }
    if (await this.users.findByEmail(dto.email)) {
      throw new ConflictException('Email already registered');
    }
    const user = await this.users.create({
      email: dto.email,
      passwordHash: await hashPassword(dto.password),
      displayName: dto.displayName,
      dateOfBirth: dto.dateOfBirth,
    });
    return this.issueTokens(user, 0);
  }

  async login(dto: LoginDto): Promise<TokenPairDto> {
    const user = await this.users.findByEmail(dto.email, { withSecrets: true });
    const ok = user
      ? await verifyPassword(dto.password, user.passwordHash)
      : false;
    if (!user || !ok) throw new UnauthorizedException('Invalid credentials');
    return this.issueTokens(user, user.tokenVersion);
  }

  async refresh(refreshToken: string): Promise<TokenPairDto> {
    let payload: RefreshPayload;
    try {
      payload = await this.jwt.verifyAsync<RefreshPayload>(refreshToken, {
        secret: this.config.get('JWT_REFRESH_SECRET', { infer: true }),
      });
    } catch {
      throw new UnauthorizedException();
    }
    if (payload.typ !== 'refresh') throw new UnauthorizedException();
    const user = await this.users.findById(payload.sub, { withSecrets: true });
    if (!user || user.tokenVersion !== payload.ver) {
      throw new UnauthorizedException();
    }
    return this.issueTokens(user, user.tokenVersion);
  }

  /** Revokes every refresh token the user holds. */
  async logoutEverywhere(userId: string): Promise<void> {
    await this.users.bumpTokenVersion(userId);
  }

  private async issueTokens(
    user: User,
    version: number,
  ): Promise<TokenPairDto> {
    const accessTtl = this.config.get('JWT_ACCESS_TTL_SECONDS', {
      infer: true,
    });
    const [accessToken, refreshToken] = await Promise.all([
      this.jwt.signAsync(
        { sub: user.id, role: user.role, typ: 'access' },
        { expiresIn: accessTtl },
      ),
      this.jwt.signAsync(
        { sub: user.id, ver: version, typ: 'refresh' } satisfies RefreshPayload,
        {
          secret: this.config.get('JWT_REFRESH_SECRET', { infer: true }),
          expiresIn: this.config.get('JWT_REFRESH_TTL_SECONDS', {
            infer: true,
          }),
        },
      ),
    ]);
    return { accessToken, refreshToken, expiresIn: accessTtl };
  }
}
